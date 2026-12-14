// What the MCP server's admin tools read and write: who is an admin, learners by email, and
// the record of every call.

import { v } from "convex/values";
import { components } from "./_generated/api.js";
import {
	internalMutation,
	internalQuery,
	type QueryCtx,
} from "./_generated/server.js";
import { trialOf } from "./trials.ts";

/** Admins are the verified accounts whose email is listed in ADMIN_EMAILS (comma separated). */
const adminEmails = () =>
	new Set(
		(process.env.ADMIN_EMAILS ?? "")
			.split(",")
			.map((e) => e.trim().toLowerCase())
			.filter(Boolean),
	);

type User = {
	_id: string;
	email: string;
	emailVerified: boolean;
	createdAt: number;
};

const userBy = async (
	ctx: QueryCtx,
	field: "_id" | "email",
	value: string,
): Promise<User | null> =>
	(await ctx.runQuery(components.betterAuth.adapter.findOne, {
		model: "user",
		where: [{ field, value }],
	})) as User | null;

export const adminFor = internalQuery({
	args: { userId: v.string() },
	returns: v.union(v.object({ email: v.string() }), v.null()),
	handler: async (ctx, args) => {
		const user = await userBy(ctx, "_id", args.userId);
		if (!(user?.emailVerified && adminEmails().has(user.email.toLowerCase()))) {
			return null;
		}
		return { email: user.email };
	},
});

export const emailsOf = internalQuery({
	args: { userIds: v.array(v.string()) },
	returns: v.record(v.string(), v.string()),
	handler: async (ctx, args) => {
		const out: Record<string, string> = {};
		for (const id of new Set(args.userIds)) {
			const user = await userBy(ctx, "_id", id);
			if (user) out[id] = user.email;
		}
		return out;
	},
});

/** A learner by email: account, logging choice, latest trial and lessons. */
export const learner = internalQuery({
	args: { email: v.string() },
	returns: v.union(
		v.object({
			userId: v.string(),
			email: v.string(),
			createdAt: v.number(),
			logsKept: v.boolean(),
			trial: v.union(
				v.object({
					trialId: v.id("trials"),
					budgetUsd: v.number(),
					spentUsd: v.number(),
					endsAt: v.number(),
				}),
				v.null(),
			),
			lessons: v.array(
				v.object({
					threadId: v.string(),
					startedAt: v.number(),
					provider: v.string(),
					trial: v.boolean(),
				}),
			),
		}),
		v.null(),
	),
	handler: async (ctx, args) => {
		const user = await userBy(ctx, "email", args.email.trim().toLowerCase());
		if (!user) return null;
		const optOut = await ctx.db
			.query("logOptOuts")
			.withIndex("by_user", (q) => q.eq("userId", user._id))
			.unique();
		const trial = await trialOf(ctx.db, user._id);
		const lessons = await ctx.db
			.query("lessons")
			.withIndex("by_user", (q) => q.eq("userId", user._id))
			.order("desc")
			.take(50);
		return {
			userId: user._id,
			email: user.email,
			createdAt: user.createdAt,
			logsKept: !optOut,
			trial: trial && {
				trialId: trial._id,
				budgetUsd: trial.budgetUsd,
				spentUsd: Math.round(trial.spentUsd * 10_000) / 10_000,
				endsAt: trial.endsAt,
			},
			lessons: lessons.map((l) => ({
				threadId: l.threadId,
				startedAt: l._creationTime,
				provider: l.provider,
				trial: Boolean(l.trial),
			})),
		};
	},
});

/** The lesson's learner, and whether they keep logs: admins read only kept lessons. */
export const lessonAccess = internalQuery({
	args: { threadId: v.string() },
	returns: v.union(
		v.object({ userId: v.string(), logsKept: v.boolean() }),
		v.null(),
	),
	handler: async (ctx, args) => {
		const lesson = await ctx.db
			.query("lessons")
			.withIndex("by_thread", (q) => q.eq("threadId", args.threadId))
			.unique();
		if (!lesson) return null;
		const optOut = await ctx.db
			.query("logOptOuts")
			.withIndex("by_user", (q) => q.eq("userId", lesson.userId))
			.unique();
		return { userId: lesson.userId, logsKept: !optOut };
	},
});

/** Records an MCP call: who made it, which tool, its arguments and how it went. */
export const recordCall = internalMutation({
	args: {
		userId: v.string(),
		email: v.string(),
		tool: v.string(),
		args: v.string(),
		ok: v.boolean(),
		error: v.optional(v.string()),
		ms: v.number(),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		await ctx.db.insert("mcpCalls", args);
		return null;
	},
});
