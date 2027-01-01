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

/** The questions the scripted tutor asks in a lesson, by kind, as its tool calls give them. */
export const scriptedQuestions = {
	number: {
		kind: "number",
		prompt:
			"An entry lasts 30 s after its last packet. That packet came at 12 s. When does the entry expire?",
		unit: "s",
	},
} as const;

/** What the learner just said, or undefined when the turn goes on after a tool's result. */
function justSaid(prompt: LanguageModelV4Prompt): string | undefined {
	const last = prompt.at(-1);
	if (last?.role !== "user") return undefined;
	// What the learner said comes first; recalled notes may follow it.
	const said = last.content[0];
	return said?.type === "text" ? said.text : "";
}

/**
 * The step in which the scripted tutor asks a question on screen, when the learner asks for one
 * by its kind ("give me an order question"), or null.
 */
function questionFor(
	prompt: LanguageModelV4Prompt,
): LanguageModelV4Content[] | null {
	const kind = justSaid(prompt)
		?.match(/\b(number) question\b/i)?.[1]
		?.toLowerCase() as keyof typeof scriptedQuestions | undefined;
	if (!kind) return null;
	return [toolCall("ask_question", scriptedQuestions[kind])];
}

const toolCall = (toolName: string, input: object): LanguageModelV4Content => ({
	type: "tool-call",
	toolCallId: crypto.randomUUID(),
	toolName,
	input: JSON.stringify(input),
});

/**
 * What the scripted tutor proposes in answer to `prompt`, or null when it only talks: a step as
 * the visit opens, then the same step at the length a learner's message names ("make it 5
 * minutes"). It reads nothing but the prompt, so a turn that runs again proposes the same.
 */
function proposalFor(prompt: LanguageModelV4Prompt) {
	const said = justSaid(prompt);
	if (said === undefined) return null;
	// The app's opening note is the first user message of a visit.
	if (prompt.filter((m) => m.role === "user").length === 1) {
		return scriptedProposal;
	}
	const minutes = Number(said.match(/\b(\d{1,3})\s*min/i)?.[1]);
	return minutes >= 1 && minutes <= 180 ? scriptedRevision(minutes) : null;
}

const streaming = (contentSteps: LanguageModelV4Content[][], pace = 20) =>
	mockModel({ contentSteps, chunkDelayInMs: pace });

/** Asked to take its time, the scripted tutor writes for seconds, so it can be stopped. */
const paceFor = (prompt: LanguageModelV4Prompt) =>
	/\btake your time\b/i.test(justSaid(prompt) ?? "") ? 250 : 20;

/**
 * Stands in for the tutor's model only: a proposal is a propose_next call and a question an
 * ask_question call like a real model's, and the Agent runs the tool. A turn that asks no
 * question on screen ends on `scriptedReply`.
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
		const question = tools.includes("ask_question")
			? questionFor(options.prompt)
			: null;
		return streaming(
			[
				question ?? [
					proposal
						? toolCall("propose_next", proposal)
						: { type: "text", text: scriptedReply },
				],
			],
			paceFor(options.prompt),
		).doStream(options);
	};
	return model;
};

/** Every prompt the scripted judge was sent, newest last. */
export const scriptedJudgePrompts: LanguageModelV4Prompt[] = [];

/** A judge that keeps the candidates numbered in `keep`. */
export const scriptedJudge = (keep: number[]): LanguageModelV4 => {
	const model = mockModel({
		content: [{ type: "text", text: JSON.stringify({ keep }) }],
	});
	const answer = model.doGenerate.bind(model);
	model.doGenerate = (options) => {
		scriptedJudgePrompts.push(options.prompt);
		return answer(options);
	};
	return model;
};

/** Every prompt the scripted indexer was sent, newest last. */
export const scriptedIndexPrompts: LanguageModelV4Prompt[] = [];

/** An indexer that names every section after the pages it was given. */
export const scriptedIndexer = (): LanguageModelV4 => {
	const model = mockModel({});
	model.doGenerate = (options) => {
		scriptedIndexPrompts.push(options.prompt);
		const pages = [
			...JSON.stringify(options.prompt).matchAll(
				/\[(?:page|slide|part) (\d+)\]/g,
			),
		].map(([, number]) => number);
		const found = {
			title: `About ${pages.join(", ")}`,
			summary: "What it says.",
			ideas: [`An idea (${pages[0]})`],
		};
		return mockModel({
			content: [{ type: "text", text: JSON.stringify(found) }],
		}).doGenerate(options);
	};
	return model;
};

/** Every prompt the scripted web search was sent, newest last. */
export const scriptedWebPrompts: LanguageModelV4Prompt[] = [];

/** What the scripted web search answers with. A test sets it; without it nothing is found. */
export const scriptedWeb: { content: LanguageModelV4Content[] } = {
	content: [],
};

export const scriptedWebSearch = (): LanguageModelV4 => {
	const model = mockModel({ content: scriptedWeb.content });
	const answer = model.doGenerate.bind(model);
	model.doGenerate = (options) => {
		scriptedWebPrompts.push(options.prompt);
		return answer(options);
	};
	return model;
};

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

/** What the scripted ear hears: how long it was, so a test sees which piece was sent. */
export const scriptedHeard = (wav: Uint8Array) =>
	`${((wav.byteLength - 44) / 32_000).toFixed(1)} seconds of speech`;
