// Lessons: start one, say something in it, and read it back with the live reply.

import { listUIMessages, syncStreams, vStreamArgs } from "@convex-dev/agent";
import { paginationOptsValidator } from "convex/server";
import { ConvexError, v } from "convex/values";
import { components, internal } from "./_generated/api.js";
import {
	internalQuery,
	mutation,
	type QueryCtx,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { keyRow } from "./keys.ts";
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
 * Starts a lesson answered on the learner's key for `provider`, or on our key for "trial";
 * returns its thread id.
 */
export const start = mutation({
	args: { provider: v.union(provider, v.literal("trial")) },
	returns: v.string(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const trial = args.provider === "trial";
		// A trial lesson runs on OpenRouter with our key.
		const on: Provider =
			args.provider === "trial" ? "openrouter" : args.provider;
		if (trial) {
			const blocked = trialBlock(await trialOf(ctx.db, userId), Date.now());
			if (blocked) throw new ConvexError(blocked);
		} else if (
			process.env.TUTOR_SCRIPT !== "1" &&
			!(await keyRow(ctx.db, userId, on))
		) {
			throw new ConvexError("Connect a model first");
		}
		const { threadId } = await tutor.createThread(ctx, { userId });
		await ctx.db.insert("lessons", {
			userId,
			threadId,
			provider: on,
			...(trial ? { trial: true } : {}),
		});
		return threadId;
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

/** A page of the lesson's messages plus, through streamArgs, the reply still being written. */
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
		return { ...page, streams };
	},
});

export const byThread = internalQuery({
	args: { threadId: v.string() },
	handler: (ctx, args) => lessonOf(ctx, args.threadId),
});
