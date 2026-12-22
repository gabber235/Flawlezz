// A conversation is one Agent thread the tutor answers for one learner: a lesson, or a visit
// to the home chat. Both are answered, metered, logged and budgeted the same way; only where
// the tutor is (and so its instructions and tools) differs.

import { ConvexError, v } from "convex/values";
import { type DatabaseReader, internalQuery } from "./_generated/server.js";
import { keyRow } from "./keys.ts";
import { type Provider, provider } from "./schema.ts";
import { trialBlock, trialOf } from "./trials.ts";

export const place = v.union(v.literal("lesson"), v.literal("home"));
export type Place = typeof place.type;

const conversation = v.object({
	place,
	userId: v.string(),
	threadId: v.string(),
	provider,
	trial: v.optional(v.boolean()),
});
export type Conversation = typeof conversation.type;

/** The lesson or home visit a thread belongs to, or null for a thread that is neither. */
export async function conversationOf(
	db: DatabaseReader,
	threadId: string,
): Promise<Conversation | null> {
	const lesson = await db
		.query("lessons")
		.withIndex("by_thread", (q) => q.eq("threadId", threadId))
		.unique();
	const found = lesson
		? { place: "lesson" as const, row: lesson }
		: await db
				.query("homeVisits")
				.withIndex("by_thread", (q) => q.eq("threadId", threadId))
				.unique()
				.then((visit) => visit && { place: "home" as const, row: visit });
	if (!found) return null;
	const { row } = found;
	return {
		place: found.place,
		userId: row.userId,
		threadId: row.threadId,
		provider: row.provider,
		...(row.trial ? { trial: true } : {}),
	};
}

export const byThread = internalQuery({
	args: { threadId: v.string() },
	returns: v.union(conversation, v.null()),
	handler: (ctx, args) => conversationOf(ctx.db, args.threadId),
});

/**
 * Who pays for a new conversation on `chosen`: the provider whose key answers it, and whether
 * it is a trial on our key. Throws when the learner cannot start one: no key for that provider,
 * or a trial that ended or spent its budget.
 */
export async function payerFor(
	db: DatabaseReader,
	userId: string,
	chosen: Provider | "trial",
): Promise<{ provider: Provider; trial: boolean }> {
	if (chosen === "trial") {
		const blocked = trialBlock(await trialOf(db, userId), Date.now());
		if (blocked) throw new ConvexError(blocked);
		// A trial runs on OpenRouter with our key.
		return { provider: "openrouter", trial: true };
	}
	if (process.env.TUTOR_SCRIPT !== "1" && !(await keyRow(db, userId, chosen))) {
		throw new ConvexError("Connect a model first");
	}
	return { provider: chosen, trial: false };
}

/**
 * Refuses a turn in a conversation nobody can pay for now: its key is gone, or its trial ended
 * or spent its budget. Checked before anything is saved, so a message is never kept without
 * the reply it would wait for.
 */
export async function checkPayer(
	db: DatabaseReader,
	c: { userId: string; provider: Provider; trial?: boolean },
): Promise<void> {
	await payerFor(db, c.userId, c.trial ? "trial" : c.provider);
}
