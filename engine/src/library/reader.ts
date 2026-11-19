import type { AssistantMessage, Tool } from "@earendil-works/pi-ai";
import type { Region } from "@flawlezz/protocol";
import Type, { type Static } from "typebox";
import { Compile } from "typebox/compile";
import type { TutorModel } from "../model.ts";
import type { Section } from "./extract.ts";

const IdeaSchema = Type.Object({
	title: Type.String({
		minLength: 1,
		maxLength: 120,
		description: "A short name for the idea, like a textbook subheading.",
	}),
	summary: Type.String({
		minLength: 1,
		maxLength: 600,
		description:
			"One or two sentences on what the idea says, in the material's own terms.",
	}),
	region: Type.String({
		minLength: 1,
		maxLength: 80,
		description:
			"The part of a subject it belongs to, such as 'Hypothesis testing' or 'Congestion control'. Reuse region names.",
	}),
	island: Type.String({
		minLength: 1,
		maxLength: 80,
		description:
			"The whole domain the region lies in, such as 'Statistics', 'Networking' or 'History'. Reuse island names; keep them few and broad.",
	}),
	needs: Type.Array(Type.String({ maxLength: 120 }), {
		maxItems: 8,
		description:
			"Titles of ideas a learner must understand first: ideas from this part or already found.",
	}),
});
const NoteIdeas = Type.Object({
	ideas: Type.Array(IdeaSchema, { maxItems: 20 }),
});
const checkIdea = Compile(IdeaSchema);

const noteIdeas: Tool = {
	name: "note_ideas",
	description: "Record the teachable ideas found in this part of the material.",
	parameters: NoteIdeas,
};

/** A JSON string, whose braces do not count, or a brace. */
const braceToken = /"(?:[^"\\]|\\.)*"|[{}]/g;

/** Where the `{` at `start` closes, braces inside JSON strings ignored; -1 when it never does. */
function closing(text: string, start: number): number {
	let depth = 0;
	braceToken.lastIndex = start;
	for (
		let token = braceToken.exec(text);
		token;
		token = braceToken.exec(text)
	) {
		if (token[0] === "{") {
			depth++;
		} else if (token[0] === "}" && --depth === 0) {
			return token.index;
		}
	}
	return -1;
}

/**
 * Each balanced `{...}` in `text`, in order. Words around the JSON may hold braces of their
 * own, such as a set {1, 2, 3}, so no single span can be assumed.
 */
function* braced(text: string): Generator<string> {
	for (
		let start = text.indexOf("{");
		start !== -1;
		start = text.indexOf("{", start + 1)
	) {
		const end = closing(text, start);
		if (end !== -1) {
			yield text.slice(start, end + 1);
		}
	}
}

const hasIdeas = (input: unknown): input is { readonly ideas: unknown[] } =>
	typeof input === "object" &&
	input !== null &&
	"ideas" in input &&
	Array.isArray(input.ideas);

/** The first JSON object with ideas that a model wrote among words. */
function ideasJson(text: string): unknown {
	for (const candidate of braced(text)) {
		try {
			const input: unknown = JSON.parse(candidate);
			if (hasIdeas(input)) {
				return input;
			}
		} catch {
			// Braces in the words around the JSON are not JSON; try the next.
		}
	}
	return undefined;
}

/** The ideas from the tool call, or from JSON in the text for models that skip tools. Invalid ideas are left out. */
function ideasIn(reply: AssistantMessage): Idea[] {
	const call = reply.content.find(
		(part) => part.type === "toolCall" && part.name === noteIdeas.name,
	);
	let input: unknown = call?.type === "toolCall" ? call.arguments : undefined;
	if (input === undefined) {
		const text = reply.content
			.map((part) => (part.type === "text" ? part.text : ""))
			.join("");
		input = ideasJson(text);
	}
	if (!hasIdeas(input)) {
		throw new ReadFailure("the model did not note any ideas");
	}
	return input.ideas.filter((idea): idea is Idea => checkIdea.Check(idea));
}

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

export const readerPrompt = `You read study material for a personal tutor, one part at a time, and note the ideas in it so the tutor can map what a learner needs to understand.

An idea is one teachable unit: a concept, a method, a result, a cluster of related facts, or a skill. Not a sentence and not a whole chapter. A typical part has 3 to 8 ideas; skip filler such as course logistics, tables of contents and acknowledgements.

When this part covers an idea already found, reuse its exact title so the two merge. Give every idea the ideas it builds on in "needs", using exact titles.

The map is a world of islands. An island is a whole domain (Statistics, Networking, History); its regions are the parts of it (Sampling, Hypothesis testing). Put each idea in a region of a few to a dozen related ideas, reusing a region or island already there whenever it fits rather than a near-duplicate name.

Write titles and summaries in the material's language. Call note_ideas once with everything from this part; call it with an empty list when the part teaches nothing.`;

/** What the reader is told about the map so far. */
export interface KnownMap {
	/** Titles of the ideas found so far, including ones set aside, so those merge too. */
	readonly titles: readonly string[];
	readonly regions: readonly Region[];
}

/** Reads one section with `model` and returns the ideas it found. */
export async function readSection(
	model: TutorModel,
	section: Section,
	known: KnownMap,
	signal: AbortSignal,
): Promise<ReadResult> {
	const islands = Map.groupBy(known.regions, (region) => region.island);
	const intro = [
		islands.size > 0
			? `Islands and their regions so far:\n${[...islands].map(([island, regions]) => `- ${island}: ${regions.map((r) => r.name).join(", ")}`).join("\n")}`
			: "No islands yet.",
		known.titles.length > 0
			? `Ideas already found:\n${known.titles.map((title) => `- ${title}`).join("\n")}`
			: "No ideas found yet.",
		`This part: ${section.where}.`,
	].join("\n\n");
	const content = section.image
		? [
				{ type: "image" as const, ...section.image },
				{ type: "text" as const, text: intro },
			]
		: `${intro}\n\n${section.text ?? ""}`;

	let reply: AssistantMessage | undefined;
	for await (const event of model(
		{
			systemPrompt: readerPrompt,
			messages: [{ role: "user", content, timestamp: Date.now() }],
			tools: [noteIdeas],
		},
		signal,
	)) {
		if (event.type === "done") {
			reply = event.message;
		}
		if (event.type === "error") {
			throw new ReadFailure(event.error.errorMessage ?? "the model stopped", {
				cause: event.error,
			});
		}
	}
	if (!reply) {
		throw new ReadFailure("the model stopped before it finished");
	}
	return { ideas: ideasIn(reply), cost: reply.usage.cost.total };
}
