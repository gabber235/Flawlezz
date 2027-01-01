// The tutor: one Agent whose model is picked per turn, on the learner's own key.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { Agent, mockModel } from "@convex-dev/agent";
import { stepCountIs, type ToolSet } from "ai";
import { ConvexError, v } from "convex/values";
import { components, internal } from "./_generated/api.js";
import type { DataModel } from "./_generated/dataModel.js";
import {
	type ActionCtx,
	internalMutation,
	type MutationCtx,
} from "./_generated/server.js";
import { type Conversation, checkPayer } from "./conversations.ts";
import { documentTools } from "./documentTools.ts";
import { required } from "./env.ts";
import { openKey } from "./keys.ts";
import { onCallUsage, onRawCall } from "./logs.ts";
import { trialModel, tutorModel, tutorModelId } from "./models.ts";
import { profileSection } from "./profile.ts";
import { homeInstructions, reading, tutorInstructions } from "./prompt.ts";
import { tutorContext } from "./recall.ts";
import { namingRefusals } from "./refusals.ts";
import { scriptedTutor } from "./scripted.ts";
import {
	drawDiagram,
	filing,
	homeTools,
	networkDesk,
	questionIn,
	searchForTurn,
	tutorTools,
} from "./tools.ts";

export { scriptedReply } from "./scripted.ts";

// Every turn picks its model in prepareCall below. The Agent needs a default; this one fails,
// so a turn that skipped the pick can never answer with something else.
const noModel = () => {
	throw new Error("The tutor's model is picked per turn in prepareCall");
};

type Part = { type: string; text?: string; toolName?: string };

/** Whether a step holds a whole reply: its words, and besides them only what needs no more. */
const saidAndFiled = (parts: readonly Part[]) => {
	const calls = parts.filter((part) => part.type === "tool-call");
	return (
		calls.length > 0 &&
		calls.every((call) => filing.has(call.toolName ?? "")) &&
		!parts.some((part) => part.type === "tool-error") &&
		parts.some((part) => part.type === "text" && part.text?.trim())
	);
};

export const tutor = new Agent(components.agent, {
	name: "Tutor",
	instructions: tutorInstructions,
	languageModel: mockModel({ doGenerate: noModel, doStream: noModel }),
	tools: tutorTools,
	// A turn may call some tools before it answers: for a question about a book it can skim, search,
	// read and look. A question on screen is its answer: the tutor waits for the learner instead of
	// talking on. So is a reply that files its notes after its words: another call to the model
	// would only add waiting.
	stopWhen: [
		stepCountIs(12),
		({ steps }) => {
			const last = steps.at(-1);
			return (
				!!last &&
				(last.toolResults.some((r) => questionIn(r) !== undefined) ||
					saidAndFiled(last.content))
			);
		},
	],
	contextHandler: tutorContext,
	rawRequestResponseHandler: onRawCall,
	usageHandler: onCallUsage,
});

async function modelFor(
	ctx: ActionCtx,
	lesson: Conversation,
): Promise<LanguageModelV4> {
	if (lesson.trial) {
		// Checked before every turn: a trial that ended or spent its budget answers no more.
		const blocked = await ctx.runQuery(internal.trials.activeTrial, {
			userId: lesson.userId,
		});
		if (blocked) throw new ConvexError(blocked);
	}
	if (process.env.TUTOR_SCRIPT === "1") {
		return scriptedTutor();
	}
	if (lesson.trial) {
		return trialModel(required("HOSTED_OPENROUTER_API_KEY"));
	}
	const key = await openKey(ctx, lesson.userId, lesson.provider);
	if (key === null) {
		throw new ConvexError("Connect a model first");
	}
	return tutorModel(lesson.provider, key, tutorModelId(lesson));
}

/**
 * A turn's reply, run as a durable job: the prompt's save schedules it in the same
 * transaction, and the Agent runs it again after a crash or a deploy. The instructions and
 * tools are picked per turn too: a lesson's, or the home chat's.
 */
export const reply = tutor.generateAction<object, DataModel, ToolSet>({
	prepareCall: async (
		ctx,
		{ threadId },
	): Promise<{
		model: LanguageModelV4;
		instructions: string;
		tools: ToolSet;
	}> => {
		const found: Conversation | null = await ctx.runQuery(
			internal.conversations.byThread,
			{ threadId },
		);
		if (!found) {
			throw new ConvexError("No such lesson");
		}
		const shown: { goal: string | null; examDate: string | null } =
			await ctx.runQuery(internal.profile.ofUser, { userId: found.userId });
		const home = found.place === "home";
		const library: boolean = await ctx.runQuery(internal.documents.any, {
			userId: found.userId,
		});
		return {
			model: namingRefusals(await modelFor(ctx, found)),
			// The profile goes last: it changes rarely, and only the end of the instructions.
			instructions: [
				home ? homeInstructions : tutorInstructions,
				library && reading,
				profileSection(shown),
			]
				.filter(Boolean)
				.join("\n\n"),
			// The home chat plans and remembers but never grades: grades come from lessons.
			tools: home
				? {
						...homeTools,
						search_sources: searchForTurn(),
						...(library ? documentTools : {}),
					}
				: {
						...tutorTools,
						search_sources: searchForTurn(),
						...(library ? documentTools : {}),
						...(process.env.FLAWLEZZ_NETWORK_DESK === "1"
							? { network_desk: networkDesk }
							: {}),
						...(process.env.FLAWLEZZ_CANVAS_WRITER === "1"
							? { draw_diagram: drawDiagram }
							: {}),
					},
		};
	},
});

/** Whether a saved tool result put a question on screen, which ends its turn. */
const asks = (part: { type: string; toolName?: string; output?: unknown }) =>
	part.type === "tool-result" &&
	questionIn({
		toolName: part.toolName ?? "",
		output: (part.output as { value?: unknown } | undefined)?.value,
	}) !== undefined;

// A turn saves a message per step (stopWhen) and one per tool it called, after its prompt.
const turnMessages = 50;

/**
 * Runs the reply to the conversation's last prompt again if it failed. The Agent repeats a
 * short outage by itself; a refusal (a trial that ended, a key that is gone or wrong) stays
 * unanswered until the learner fixed it and asks again. True when a reply is on its way, also
 * one still being written, so asking twice answers once.
 */
export async function answerAgain(
	ctx: MutationCtx,
	conversation: Omit<Conversation, "place">,
): Promise<boolean> {
	const { threadId, userId } = conversation;
	const { page } = await ctx.runQuery(
		components.agent.messages.listMessagesByThreadId,
		{
			threadId,
			order: "desc",
			statuses: ["success"],
			paginationOpts: { numItems: turnMessages, cursor: null },
		},
	);
	const prompt = page.find((m) => m.message?.role === "user");
	const last = page[0];
	// Every tool result is a message of its own, after the one that holds the words and calls.
	const at = page.findIndex((m) => m.message?.role !== "tool");
	const said = page[at]?.message;
	const filed = page
		.slice(0, Math.max(at, 0))
		.every(
			(m) =>
				m.message?.role === "tool" &&
				m.message.content.every(
					(part) =>
						part.type === "tool-result" &&
						!part.output?.type.startsWith("error"),
				),
		);
	const answered =
		(last?.message?.role === "assistant" && !last.tool) ||
		(last?.message?.role === "tool" &&
			(last.message.content.some(asks) ||
				(filed &&
					said?.role === "assistant" &&
					typeof said.content !== "string" &&
					saidAndFiled(said.content))));
	if (!prompt || answered) return false;
	await checkPayer(ctx.db, conversation);
	// Goes on from the steps the failed run saved.
	if (await tutor.retryGeneration(ctx, { threadId })) return true;
	// The Agent gives up on a turn the provider refused for good, such as a wrong key, and after
	// its last retry. The learner may have fixed the cause, so the prompt gets a new turn.
	await tutor.saveMessages(ctx, {
		threadId,
		userId,
		messages: [],
		promptMessageId: prompt._id,
		skipEmbeddings: true,
		generate: internal.tutor.reply,
	});
	return true;
}

/**
 * Ends the reply being written, also one that has not begun, and returns the prompt it answered
 * and the streams it was writing. Null when there was none, or when `at` is not its order.
 */
export async function endReply(
	ctx: MutationCtx,
	threadId: string,
	at?: number,
) {
	const { page } = await ctx.runQuery(
		components.agent.messages.listMessagesByThreadId,
		{
			threadId,
			order: "desc",
			statuses: ["success"],
			paginationOpts: { numItems: turnMessages, cursor: null },
		},
	);
	const prompt = page.find((m) => m.message?.role === "user");
	if (!prompt) return null;
	const { order } = prompt;
	if (at !== undefined && at !== order) return null;
	const live = await ctx.runQuery(components.agent.streams.list, {
		threadId,
		startOrder: order,
		statuses: ["streaming"],
	});
	const stopped = await ctx.runMutation(components.agent.streams.abortByOrder, {
		threadId,
		order,
		reason: "Stopped by the learner",
	});
	return stopped ? { prompt, streamIds: live.map((s) => s.streamId) } : null;
}

/**
 * Stops the reply being written, also one that has not begun. What the learner could already
 * read stays as the tutor's reply, so both still have it in the next turn. It is read only once
 * the writing has stopped: reading along with it conflicts with every piece still being added,
 * and then nothing would stop.
 *
 * `at` is the order of the turn the learner saw. A request that arrives after they went on must
 * not stop the next reply. Returns the order of the turn it stopped, or null when there was no
 * reply to stop: one that just finished is left as it is.
 */
export async function stopReply(
	ctx: MutationCtx,
	{ threadId, userId }: Omit<Conversation, "place">,
	at?: number,
): Promise<number | null> {
	const ended = await endReply(ctx, threadId, at);
	if (!ended) return null;
	const { prompt, streamIds } = ended;
	if (streamIds.length) {
		await ctx.scheduler.runAfter(0, internal.tutor.keepStopped, {
			threadId,
			userId,
			promptMessageId: prompt._id,
			streamIds,
		});
	}
	return prompt.order;
}

/** Saves what a stopped reply had said. */
export const keepStopped = internalMutation({
	args: {
		threadId: v.string(),
		userId: v.string(),
		promptMessageId: v.string(),
		streamIds: v.array(v.string()),
	},
	returns: v.null(),
	handler: async (ctx, { threadId, userId, promptMessageId, streamIds }) => {
		const content = await textOf(ctx, threadId, streamIds);
		if (content) {
			await tutor.saveMessage(ctx, {
				threadId,
				userId,
				promptMessageId,
				message: { role: "assistant", content },
				skipEmbeddings: true,
			});
		}
		return null;
	},
});

/** The words of a reply's streams, those before and after a tool apart. */
async function textOf(ctx: MutationCtx, threadId: string, streamIds: string[]) {
	let text = "";
	for (const streamId of streamIds) {
		let cursor = 0;
		// Each read holds a limited number of bytes.
		for (;;) {
			const deltas = await ctx.runQuery(components.agent.streams.listDeltas, {
				threadId,
				cursors: [{ streamId, cursor }],
			});
			const last = deltas.at(-1);
			if (!last) break;
			cursor = last.end;
			for (const part of deltas.flatMap((d) => d.parts)) {
				if (part.type === "text-start" && text) text += "\n\n";
				if (part.type === "text-delta") text += part.delta;
			}
		}
	}
	return text.trim();
}
