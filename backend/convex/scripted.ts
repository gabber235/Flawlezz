// Stand ins for the models, for tests and local runs without a key (TUTOR_SCRIPT=1).

import type {
	EmbeddingModelV4,
	LanguageModelV4,
	LanguageModelV4Content,
	LanguageModelV4Prompt,
} from "@ai-sdk/provider";
import { mockModel } from "@convex-dev/agent";

/** A reply streamed a word at a time, the same every turn. */
export const scriptedReply =
	"Before we start: if a router keeps one entry per sender and a sender crashes without a word, what happens to its entry?";

/** Every prompt the scripted tutor was sent, newest last, so tests can see the context. */
export const scriptedPrompts: unknown[] = [];

/** The names of the tools each of those prompts offered, in the same order. */
export const scriptedTools: string[][] = [];

/**
 * Steps the next scripted turn plays instead of the reply, one model call each, such as a tool
 * call and then text. A test sets it; the turn that uses it clears it.
 */
export const scriptedSteps: { next?: LanguageModelV4Content[][] } = {};

/** The step the scripted tutor proposes as a home visit opens. */
export const scriptedProposal = {
	pick: { title: "Router entries", why: "Trace the timeout", minutes: 20 },
	alternatives: [{ title: "Packets", why: "Follow one packet" }],
};

/** The same step cut to the `minutes` the learner asked for. */
export const scriptedRevision = (minutes: number) => ({
	pick: {
		...scriptedProposal.pick,
		minutes,
		scope: "One router and one crashed sender",
	},
	alternatives: [],
});

/**
 * What the scripted tutor proposes in answer to `prompt`, or null when it only talks: a step as
 * the visit opens, then the same step at the length a learner's message names ("make it 5
 * minutes"). It reads nothing but the prompt, so a turn that runs again proposes the same.
 */
function proposalFor(prompt: LanguageModelV4Prompt) {
	const last = prompt.at(-1);
	// After a tool's result the turn goes on to its reply.
	if (last?.role !== "user") return null;
	// The app's opening note is the first user message of a visit.
	if (prompt.filter((m) => m.role === "user").length === 1) {
		return scriptedProposal;
	}
	// What the learner said comes first; recalled notes may follow it.
	const said = last.content[0];
	const minutes = Number(
		said?.type === "text" && said.text.match(/\b(\d{1,3})\s*min/i)?.[1],
	);
	return minutes >= 1 && minutes <= 180 ? scriptedRevision(minutes) : null;
}

const streaming = (contentSteps: LanguageModelV4Content[][]) =>
	mockModel({ contentSteps, chunkDelayInMs: 20 });

/**
 * Stands in for the tutor's model only: a proposal is a propose_next call like a real model's,
 * and the Agent runs the tool. Every turn ends on `scriptedReply`.
 */
export const scriptedTutor = (): LanguageModelV4 => {
	const steps = scriptedSteps.next;
	scriptedSteps.next = undefined;
	const played = steps && streaming(steps);
	const model = streaming([]);
	model.doStream = (options) => {
		const tools = (options.tools ?? []).map((t) => t.name);
		scriptedPrompts.push(options.prompt);
		scriptedTools.push(tools);
		if (played) return played.doStream(options);
		const proposal = tools.includes("propose_next")
			? proposalFor(options.prompt)
			: null;
		return streaming([
			[
				proposal
					? {
							type: "tool-call",
							toolCallId: crypto.randomUUID(),
							toolName: "propose_next",
							input: JSON.stringify(proposal),
						}
					: { type: "text", text: scriptedReply },
			],
		]).doStream(options);
	};
	return model;
};

/** A judge that keeps the candidates numbered in `keep`. */
export const scriptedJudge = (keep: number[]): LanguageModelV4 =>
	mockModel({
		content: [{ type: "text", text: JSON.stringify({ keep }) }],
	});

const dims = 64;
const words = (text: string) => text.toLowerCase().match(/\p{L}+/gu) ?? [];

/**
 * A bag of words embedding: texts that share words are close. Enough to tell meaning search
 * from word search in tests, and to see that a note's embedding follows its text.
 */
export const scriptedEmbed: { id: string; model: EmbeddingModelV4 } = {
	id: "scripted-words",
	model: {
		specificationVersion: "v4",
		provider: "scripted",
		modelId: "scripted-words",
		maxEmbeddingsPerCall: 100,
		supportsParallelCalls: true,
		doEmbed: async ({ values }) => ({
			embeddings: values.map((text) => {
				const v = new Array<number>(dims).fill(0);
				for (const w of words(text)) {
					let h = 0;
					for (const c of w) h = (h * 31 + c.charCodeAt(0)) % dims;
					v[h] = (v[h] ?? 0) + 1;
				}
				return v;
			}),
			warnings: [],
		}),
	},
};
