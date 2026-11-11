import type { AssistantMessage, Tool } from "@earendil-works/pi-ai";
import Type, { type Static } from "typebox";
import { Compile } from "typebox/compile";
import type { TutorModel } from "../model.ts";
import type { Section } from "./extract.ts";

const IdeaSchema = Type.Object({
  title: Type.String({ minLength: 1, maxLength: 120, description: "A short name for the idea, like a textbook subheading." }),
  summary: Type.String({ minLength: 1, maxLength: 600, description: "One or two sentences on what the idea says, in the material's own terms." }),
  topic: Type.String({ minLength: 1, maxLength: 80, description: "The broad subject it belongs to, such as 'Software testing' or 'Cell biology'. Reuse topic names." }),
  needs: Type.Array(Type.String({ maxLength: 120 }), { maxItems: 8, description: "Titles of ideas a learner must understand first: ideas from this part or already found." }),
});
const NoteIdeas = Type.Object({ ideas: Type.Array(IdeaSchema, { maxItems: 20 }) });
const checkIdea = Compile(IdeaSchema);

export type Idea = Static<typeof IdeaSchema>;

export interface ReadResult {
  readonly ideas: readonly Idea[];
  /** Dollars the provider charged for this read. */
  readonly cost: number;
}

/** The model failed to read a section; the message is the provider's or explains what went wrong. */
export class ReadFailure extends Error {
  override readonly name = "ReadFailure";
}

const noteIdeas: Tool = {
  name: "note_ideas",
  description: "Record the teachable ideas found in this part of the material.",
  parameters: NoteIdeas,
};

export const readerPrompt = `You read study material for a personal tutor, one part at a time, and note the ideas in it so the tutor can map what a learner needs to understand.

An idea is one teachable unit: a concept, a method, a result, a cluster of related facts, or a skill. Not a sentence and not a whole chapter. A typical part has 3 to 8 ideas; skip filler such as course logistics, tables of contents and acknowledgements.

When this part covers an idea already found, reuse its exact title so the two merge. Give every idea the ideas it builds on in "needs", using exact titles.

Write titles and summaries in the material's language. Call note_ideas once with everything from this part; call it with an empty list when the part teaches nothing.`;

/** Reads one section with `model` and returns the ideas it found. `known` are titles found so far. */
export async function readSection(model: TutorModel, section: Section, known: readonly string[], signal: AbortSignal): Promise<ReadResult> {
  const intro = `${known.length > 0 ? `Ideas already found:\n${known.map((title) => `- ${title}`).join("\n")}` : "No ideas found yet."}\n\nThis part: ${section.where}.`;
  const content = section.image ? [{ type: "image" as const, ...section.image }, { type: "text" as const, text: intro }] : `${intro}\n\n${section.text ?? ""}`;

  let reply: AssistantMessage | undefined;
  for await (const event of model({ systemPrompt: readerPrompt, messages: [{ role: "user", content, timestamp: Date.now() }], tools: [noteIdeas] }, signal)) {
    if (event.type === "done") reply = event.message;
    if (event.type === "error") throw new ReadFailure(event.error.errorMessage ?? "the model stopped", { cause: event.error });
  }
  if (!reply) throw new ReadFailure("the model stopped before it finished");
  return { ideas: ideasIn(reply), cost: reply.usage.cost.total };
}

/** The ideas from the tool call, or from JSON in the text for models that skip tools. Invalid ideas are left out. */
function ideasIn(reply: AssistantMessage): Idea[] {
  const call = reply.content.find((part) => part.type === "toolCall" && part.name === noteIdeas.name);
  let input: unknown = call?.type === "toolCall" ? call.arguments : undefined;
  if (input === undefined) {
    const text = reply.content.map((part) => (part.type === "text" ? part.text : "")).join("");
    const json = text.match(/\{[\s\S]*\}/)?.[0];
    try {
      input = json ? JSON.parse(json) : undefined;
    } catch {
      input = undefined;
    }
  }
  const ideas = input && typeof input === "object" && "ideas" in input && Array.isArray(input.ideas) ? (input.ideas as unknown[]) : undefined;
  if (!ideas) throw new ReadFailure("the model did not note any ideas");
  return ideas.filter((idea): idea is Idea => checkIdea.Check(idea));
}
