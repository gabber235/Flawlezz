// Lessons: start one, say something in it, read it back with the live reply, and list them.

import process from "node:process";
import { listUIMessages, syncStreams, vStreamArgs } from "@convex-dev/agent";
import {
	paginationOptsValidator,
	paginationResultValidator,
} from "convex/server";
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
		// The preview is the learner's first message: this one in a new lesson, an earlier one
		// in a lesson from before previews were kept, so read it back from the thread.
		const preview =
			lesson.preview ?? (await firstWords(ctx, lesson.threadId)) ?? undefined;
		await ctx.db.patch(lesson._id, { lastActivityAt: Date.now(), preview });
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

const PREVIEW_CHARS = 80;

/**
 * One line of what the learner said, at most PREVIEW_CHARS code points with the ellipsis, cut
 * at a word when one is near. It counts code points, so a cut never splits a surrogate pair.
 */
export function previewOf(text: string): string {
	const chars = Array.from(text.replace(/\s+/g, " ").trim());
	if (chars.length <= PREVIEW_CHARS) return chars.join("");
	const cut = chars.slice(0, PREVIEW_CHARS - 1);
	const space = cut.lastIndexOf(" ");
	const kept = space > PREVIEW_CHARS / 2 ? cut.slice(0, space) : cut;
	return `${kept.join("").trimEnd()}…`;
}

const readThread = (
	ctx: QueryCtx,
	threadId: string,
	order: "asc" | "desc",
	numItems: number,
) =>
	ctx.runQuery(components.agent.messages.listMessagesByThreadId, {
		threadId,
		order,
		excludeToolMessages: true,
		paginationOpts: { numItems, cursor: null },
	});

/** The preview of the learner's first message in the thread, or null if they said nothing. */
async function firstWords(ctx: QueryCtx, threadId: string) {
	const { page } = await readThread(ctx, threadId, "asc", 10);
	const first = page.find((m) => m.message?.role === "user" && m.text);
	return first?.text ? previewOf(first.text) : null;
}

const lessonSummary = v.object({
	threadId: v.string(),
	provider: v.union(provider, v.literal("trial")),
	lastActivityAt: v.number(),
	preview: v.union(v.string(), v.null()),
});
type LessonSummary = typeof lessonSummary.type;

/**
 * What a lesson from before lastActivityAt existed says about itself, read from its thread:
 * when the learner last spoke and their first words, or null if nobody spoke in it.
 */
async function fromThread(
	ctx: QueryCtx,
	threadId: string,
): Promise<{ lastActivityAt: number; preview: string | null } | null> {
	const latest = (await readThread(ctx, threadId, "desc", 10)).page;
	if (latest.length === 0) return null;
	const spoke = latest.find((m) => m.message?.role === "user") ?? latest[0];
	return {
		lastActivityAt: spoke?._creationTime ?? 0,
		preview: await firstWords(ctx, threadId),
	};
}

/**
 * The signed-in learner's lessons, most recent learner activity first, to resume one on any
 * device. Lessons nobody spoke in are left out. Lessons from before lastActivityAt was kept
 * come after the rest, newest start first, with their times read from the thread. Pages may
 * come back short, even empty, while isDone is false: keep loading.
 */
export const list = query({
	args: { paginationOpts: paginationOptsValidator },
	returns: paginationResultValidator(lessonSummary),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const result = await ctx.db
			.query("lessons")
			.withIndex("by_user_activity", (q) => q.eq("userId", userId))
			.order("desc")
			.paginate(args.paginationOpts);
		const page = await Promise.all(
			result.page.map(async (lesson): Promise<LessonSummary | null> => {
				const shown =
					lesson.lastActivityAt === undefined
						? await fromThread(ctx, lesson.threadId)
						: {
								lastActivityAt: lesson.lastActivityAt,
								preview: lesson.preview ?? null,
							};
				return (
					shown && {
						threadId: lesson.threadId,
						provider: lesson.trial ? "trial" : lesson.provider,
						...shown,
					}
				);
			}),
		);
		return {
			page: page.filter((l) => l !== null),
			isDone: result.isDone,
			continueCursor: result.continueCursor,
		};
	},
});

export const byThread = internalQuery({
	args: { threadId: v.string() },
	handler: (ctx, args) => lessonOf(ctx, args.threadId),
});
