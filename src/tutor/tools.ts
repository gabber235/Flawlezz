import { Type, type Static, type TSchema } from "typebox";
import type { Goal, Note } from "../goal.ts";
import type { Activity, TutorTool } from "./loop.ts";

function tool<T extends TSchema>(
  name: string,
  description: string,
  parameters: T,
  activity: Activity,
  run: (args: Static<T>) => Promise<string>,
): TutorTool {
  return { definition: { name, description, parameters }, activity, run: (args) => run(args as Static<T>) };
}

function localTimestamp(now: Date): string {
  const pad = (n: number) => String(Math.abs(Math.trunc(n))).padStart(2, "0");
  const offset = -now.getTimezoneOffset();
  const date = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
  return `${date}T${pad(now.getHours())}:${pad(now.getMinutes())}${offset < 0 ? "-" : "+"}${pad(offset / 60)}:${pad(offset % 60)}`;
}

const NOTE = Type.Union([Type.Literal("map"), Type.Literal("knowledge")], {
  description: "map: concepts and units as a graph. knowledge: what the learner knows, with memory strength.",
});

/** The tools a tutor has while teaching one goal. */
export function tutorTools(goal: Goal): TutorTool[] {
  return [
    tool("list_materials", "List the learning material for this goal.", Type.Object({}), "reading", async () => goal.materials().join("\n") || "no material yet"),
    tool(
      "read_material",
      "Read one material. For a PDF, choose pages with from_page and to_page; the reply says how many pages exist.",
      Type.Object({ name: Type.String(), from_page: Type.Optional(Type.Integer({ minimum: 1 })), to_page: Type.Optional(Type.Integer({ minimum: 1 })) }),
      "reading",
      ({ name, from_page, to_page }) => goal.readMaterial(name, { fromPage: from_page, toPage: to_page }),
    ),
    tool("read_notes", "Read the map or the memory of this learner. Empty when not written yet.", Type.Object({ file: NOTE }), "remembering", ({ file }) => goal.readNote(file as Note)),
    tool(
      "write_notes",
      "Replace the whole map or memory with valid YAML.",
      Type.Object({ file: NOTE, content: Type.String() }),
      "remembering",
      async ({ file, content }) => {
        await goal.writeNote(file as Note, content);
        return "saved";
      },
    ),
    tool("get_time", "The current local date and time.", Type.Object({}), "thinking", async () => localTimestamp(new Date())),
  ];
}
