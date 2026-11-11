import type { Tool, ToolCall } from "@earendil-works/pi-ai";
import Type from "typebox";
import { Compile } from "typebox/compile";
import type { MaterialLibrary } from "./library/library.ts";

/** A tool the tutor can call during its turn. Runs never throw; failures come back as text the model can act on. */
export interface TutorTool {
  readonly tool: Tool;
  run(args: unknown): Promise<string>;
}

const NoteKnowledge = Type.Object({
  idea: Type.String({ minLength: 1, maxLength: 120, description: "The idea's title on the map. A new title adds the idea to the map." }),
  state: Type.Union([Type.Literal("knows"), Type.Literal("partly"), Type.Literal("not-yet")], { description: "Where the learner stands on it." }),
  evidence: Type.String({ minLength: 1, maxLength: 400, description: "What you saw, in one sentence, so you can build on it later." }),
  topic: Type.Optional(Type.String({ maxLength: 80, description: "Only for a new idea: the topic it belongs to." })),
});
const checkNoteKnowledge = Compile(NoteKnowledge);

/** The tools every tutor turn has. */
export function tutorTools(library: MaterialLibrary): readonly TutorTool[] {
  return [
    {
      tool: {
        name: "note_knowledge",
        description: "Silently record where the learner stands on one idea, after they showed it (an answer, an explanation, a mistake). The learner never sees this.",
        parameters: NoteKnowledge,
      },
      async run(args) {
        if (!checkNoteKnowledge.Check(args)) return `Not noted: ${checkNoteKnowledge.Errors(args)[0]?.message ?? "invalid arguments"}.`;
        const { title, added } = library.noteKnowledge(args);
        return added ? `Added "${title}" to the map and noted it.` : `Noted for "${title}".`;
      },
    },
  ];
}

/** Runs one tool call against `tools` and returns the text for the model. */
export async function runToolCall(tools: readonly TutorTool[], call: ToolCall): Promise<{ readonly text: string; readonly isError: boolean }> {
  const tool = tools.find((t) => t.tool.name === call.name);
  if (!tool) return { text: `There is no tool called ${call.name}.`, isError: true };
  try {
    return { text: await tool.run(call.arguments), isError: false };
  } catch (error) {
    console.error(`tool ${call.name} failed:`, error);
    return { text: `${call.name} failed. Carry on without it.`, isError: true };
  }
}
