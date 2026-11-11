import type { Tool, ToolCall } from "@earendil-works/pi-ai";
import Type, { type Static } from "typebox";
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

const StartLesson = Type.Object({
  idea: Type.String({ minLength: 1, maxLength: 120, description: "The title of the idea on the map that the lesson teaches." }),
  title: Type.String({ minLength: 1, maxLength: 80, description: "What the learner sees, short: 'Where sample averages land'." }),
  why: Type.String({ minLength: 1, maxLength: 300, description: "Why this idea now, in one sentence built on what they know." }),
  minutes: Type.Integer({ minimum: 5, maximum: 60, description: "About how long it takes." }),
});
const checkStartLesson = Compile(StartLesson);

const FinishLesson = Type.Object({
  learned: Type.Array(Type.String({ minLength: 1, maxLength: 120 }), { minItems: 1, maxItems: 12, description: "Titles of the ideas on the map that are now the learner's." }),
  summary: Type.String({ minLength: 1, maxLength: 300, description: "What they can do now, in one sentence." }),
});
const checkFinishLesson = Compile(FinishLesson);

const invalid = (errors: Iterable<{ message: string }>) => `Not done: ${[...errors][0]?.message ?? "invalid arguments"}.`;

/** Records where the learner stands on an idea; every turn has it. */
export function noteKnowledgeTool(library: Pick<MaterialLibrary, "noteKnowledge">): TutorTool {
  return {
    tool: {
      name: "note_knowledge",
      description: "Silently record where the learner stands on one idea, after they showed it (an answer, an explanation, a mistake). The learner never sees this.",
      parameters: NoteKnowledge,
    },
    async run(args) {
      if (!checkNoteKnowledge.Check(args)) return invalid(checkNoteKnowledge.Errors(args));
      const { title, added } = library.noteKnowledge(args);
      return added ? `Added "${title}" to the map and noted it.` : `Noted for "${title}".`;
    },
  };
}

/** Opens a lesson from the main chat. `start` does the opening and returns what to tell the model. */
export function startLessonTool(start: (plan: Static<typeof StartLesson>) => Promise<string>): TutorTool {
  return {
    tool: {
      name: "start_lesson",
      description: "Open a lesson on one idea, once the learner agreed. The app switches to the lesson, which is its own place with its own conversation.",
      parameters: StartLesson,
    },
    async run(args) {
      return checkStartLesson.Check(args) ? start(args) : invalid(checkStartLesson.Errors(args));
    },
  };
}

/** Closes the lesson it runs in. `finish` does the closing and returns what to tell the model. */
export function finishLessonTool(finish: (result: Static<typeof FinishLesson>) => string): TutorTool {
  return {
    tool: {
      name: "finish_lesson",
      description: "Close this lesson once the learner can use the idea. The app shows the map with what they learned lighting up.",
      parameters: FinishLesson,
    },
    async run(args) {
      return checkFinishLesson.Check(args) ? finish(args) : invalid(checkFinishLesson.Errors(args));
    },
  };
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
