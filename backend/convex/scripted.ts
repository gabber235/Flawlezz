// Stand ins for the models, for tests and local runs without a key (TUTOR_SCRIPT=1).

import type {
	EmbeddingModelV4,
	LanguageModelV4,
	LanguageModelV4Content,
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

export const scriptedTutor = (): LanguageModelV4 => {
	const steps = scriptedSteps.next;
	scriptedSteps.next = undefined;
	const model = mockModel({
		contentSteps: steps ?? [[{ type: "text", text: scriptedReply }]],
		chunkDelayInMs: 20,
	});
	const stream = model.doStream.bind(model);
	model.doStream = (options) => {
		scriptedPrompts.push(options.prompt);
		scriptedTools.push((options.tools ?? []).map((t) => t.name));
		return stream(options);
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
