// Lessons: start one, say something in it, and read it back with the live reply.

import { listUIMessages, syncStreams, vStreamArgs } from "@convex-dev/agent";
import { paginationOptsValidator } from "convex/server";
import { ConvexError, v } from "convex/values";
import { components, internal } from "./_generated/api.js";
import {
	internalQuery,
	type MutationCtx,
	mutation,
	type QueryCtx,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { payerFor } from "./conversations.ts";
import { type Provider, provider } from "./schema.ts";
import { trialBlock, trialOf } from "./trials.ts";
import { tutor } from "./tutor.ts";

const lessonOf = (ctx: QueryCtx, threadId: string) =>
	ctx.db
		.query("lessons")
		.withIndex("by_thread", (q) => q.eq("threadId", threadId))
		.unique();

/** The learner's own lesson, or an error: nobody reads or writes someone else's lesson. */
async function ownLesson(ctx: QueryCtx, threadId: string) {
	const userId = await signedIn(ctx);
	const lesson = await lessonOf(ctx, threadId);
	if (!lesson || lesson.userId !== userId) {
		throw new ConvexError("This lesson is not yours");
	}
	return lesson;
}

/**
 * Makes a lesson for `userId` paid by `payer`. With `opening`, the app's note of what the lesson
 * is about, the tutor speaks first: the note is the first turn's prompt, hidden from the
 * learner, and its reply is scheduled in the same transaction. Without it the lesson waits for
 * the learner's first message.
 */
export async function createLesson(
	ctx: MutationCtx,
	userId: string,
	payer: { provider: Provider; trial: boolean },
	opening?: string,
): Promise<string> {
	const { threadId } = await tutor.createThread(ctx, { userId });
	let openingMessageId: string | undefined;
	if (opening !== undefined) {
		const saved: { messageId: string } = await tutor.saveMessage(ctx, {
			threadId,
			userId,
			// Tagged like a learner's message, so recall places the notes that fit the step.
			message: {
				role: "user",
				content: opening,
				providerOptions: { flawlezz: { turn: crypto.randomUUID() } },
			},
			skipEmbeddings: true,
			generate: internal.tutor.reply,
		});
		openingMessageId = saved.messageId;
	}
	await ctx.db.insert("lessons", {
		userId,
		threadId,
		provider: payer.provider,
		...(payer.trial ? { trial: true } : {}),
		...(openingMessageId ? { openingMessageId } : {}),
	});
	return threadId;
}

/**
 * Starts a lesson answered on the learner's key for `provider`, or on our key for "trial";
 * returns its thread id.
 */
export const start = mutation({
	args: { provider: v.union(provider, v.literal("trial")) },
	returns: v.string(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const payer = await payerFor(ctx.db, userId, args.provider);
		return await createLesson(ctx, userId, payer);
	},
});

/** Saves what the learner said and schedules the tutor's reply in the same transaction. */
export const send = mutation({
	args: { threadId: v.string(), text: v.string() },
	returns: v.string(),
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		const text = args.text.trim();
		if (!text) {
			throw new ConvexError("Say something first");
		}
		if (lesson.trial) {
			const blocked = trialBlock(
				await trialOf(ctx.db, lesson.userId),
				Date.now(),
			);
			if (blocked) throw new ConvexError(blocked);
		}
		const { messageId }: { messageId: string } = await tutor.saveMessage(ctx, {
			threadId: lesson.threadId,
			userId: lesson.userId,
			// The tag names this turn, so recall can place its notes after this message in
			// every later turn (convex/recall.ts). Providers ignore an option they don't know.
			message: {
				role: "user",
				content: text,
				providerOptions: { flawlezz: { turn: crypto.randomUUID() } },
			},
			skipEmbeddings: true,
			generate: internal.tutor.reply,
		});
		return messageId;
	},
});

/**
 * A page of the lesson's messages plus, through streamArgs, the reply still being written. A
 * lesson started from the home screen begins with the tutor's message: nothing of the learner's
 * comes before it.
 */
export const messages = query({
	args: {
		threadId: v.string(),
		paginationOpts: paginationOptsValidator,
		streamArgs: vStreamArgs,
	},
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		const page = await listUIMessages(ctx, components.agent, {
			threadId: lesson.threadId,
			paginationOpts: args.paginationOpts,
		});
		const streams = await syncStreams(ctx, components.agent, {
			threadId: lesson.threadId,
			streamArgs: args.streamArgs,
		});
		// A lesson started from the home screen opens on the app's note: the learner never sees it.
		return {
			...page,
			page: page.page.filter((m) => m.id !== lesson.openingMessageId),
			streams,
		};
	},
});

export const byThread = internalQuery({
	args: { threadId: v.string() },
	handler: (ctx, args) => lessonOf(ctx, args.threadId),
});
