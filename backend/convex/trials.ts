// Free trials on our key, by invite only, each with a budget. Admins make and manage invites
// and trials through the MCP server; a learner redeems an invite code here.

import { ConvexError, v } from "convex/values";
import { internal } from "./_generated/api.js";
import type { Doc, Id } from "./_generated/dataModel.js";
import {
	type DatabaseReader,
	internalAction,
	internalMutation,
	internalQuery,
	mutation,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";

const day = 24 * 60 * 60 * 1000;

async function sha256(text: string): Promise<string> {
	const bytes = await crypto.subtle.digest(
		"SHA-256",
		new TextEncoder().encode(text),
	);
	return [...new Uint8Array(bytes)]
		.map((b) => b.toString(16).padStart(2, "0"))
		.join("");
}

// Codes are read aloud and typed: no 0, O, 1, I or L.
const alphabet = "23456789ABCDEFGHJKMNPQRSTUVWXYZ";
/** A code like FLZ-7K3M-QW9P-XT4R: 12 random characters, about 59 bits. */
function newCode(): string {
	const random = crypto.getRandomValues(new Uint8Array(12));
	const chars = [...random].map((b) => alphabet[b % alphabet.length]);
	return `FLZ-${chars.slice(0, 4).join("")}-${chars.slice(4, 8).join("")}-${chars.slice(8).join("")}`;
}

// Case, spaces and dashes don't matter when a code is typed.
const normalize = (code: string) =>
	code.toUpperCase().replace(/[^0-9A-Z]/g, "");

export const trialOf = (db: DatabaseReader, userId: string) =>
	db
		.query("trials")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.order("desc")
		.first();

/** Why a trial can't pay for a turn now, or null when it can. */
export function trialBlock(
	trial: Doc<"trials"> | null,
	now: number,
): string | null {
	if (!trial) return "You have no trial";
	if (trial.ended || trial.endsAt <= now) return "Your trial has ended";
	if (trial.spentUsd >= trial.budgetUsd) return "Your trial budget is used up";
	return null;
}

/** Makes an invite and returns its code, the only time the code is shown. */
export const createInvite = internalAction({
	args: {
		budgetUsd: v.number(),
		days: v.number(),
		note: v.optional(v.string()),
		createdBy: v.string(),
	},
	returns: v.object({ code: v.string(), inviteId: v.id("invites") }),
	handler: async (
		ctx,
		args,
	): Promise<{ code: string; inviteId: Id<"invites"> }> => {
		if (!(args.budgetUsd > 0 && args.budgetUsd <= 500)) {
			throw new ConvexError("A budget is more than 0 and at most 500 dollars");
		}
		if (!(Number.isInteger(args.days) && args.days >= 1 && args.days <= 365)) {
			throw new ConvexError("A trial lasts 1 to 365 days");
		}
		// The code is made in an action: mutations get seeded randomness.
		const code = newCode();
		const inviteId: Id<"invites"> = await ctx.runMutation(
			internal.trials.storeInvite,
			{
				...args,
				codeHash: await sha256(normalize(code)),
			},
		);
		return { code, inviteId };
	},
});

export const storeInvite = internalMutation({
	args: {
		codeHash: v.string(),
		budgetUsd: v.number(),
		days: v.number(),
		note: v.optional(v.string()),
		createdBy: v.string(),
	},
	returns: v.id("invites"),
	handler: (ctx, args) => ctx.db.insert("invites", args),
});

/** Starts the learner's trial from an invite code. Each code works once. */
export const redeem = mutation({
	args: { code: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const codeHash = await sha256(normalize(args.code));
		const invite = await ctx.db
			.query("invites")
			.withIndex("by_code", (q) => q.eq("codeHash", codeHash))
			.unique();
		if (!invite || invite.revoked || invite.redeemedBy) {
			throw new ConvexError("That invite code does not work");
		}
		const now = Date.now();
		if (trialBlock(await trialOf(ctx.db, userId), now) === null) {
			throw new ConvexError("You already have a trial");
		}
		await ctx.db.patch(invite._id, { redeemedBy: userId, redeemedAt: now });
		await ctx.db.insert("trials", {
			userId,
			inviteId: invite._id,
			budgetUsd: invite.budgetUsd,
			spentUsd: 0,
			endsAt: now + invite.days * day,
		});
		return null;
	},
});

const trialView = v.object({
	budgetUsd: v.number(),
	spentUsd: v.number(),
	endsAt: v.number(),
	active: v.boolean(),
});

/** The learner's latest trial, or null. */
export const mine = query({
	args: {},
	returns: v.union(trialView, v.null()),
	handler: async (ctx) => {
		const trial = await trialOf(ctx.db, await signedIn(ctx));
		if (!trial) return null;
		return {
			budgetUsd: trial.budgetUsd,
			spentUsd: trial.spentUsd,
			endsAt: trial.endsAt,
			active: trialBlock(trial, Date.now()) === null,
		};
	},
});

export const activeTrial = internalQuery({
	args: { userId: v.string() },
	returns: v.union(v.string(), v.null()),
	handler: async (ctx, args) =>
		trialBlock(await trialOf(ctx.db, args.userId), Date.now()),
});

// Admin operations, called by the MCP server's tools.

export const listInvites = internalQuery({
	args: {},
	returns: v.array(
		v.object({
			inviteId: v.id("invites"),
			createdAt: v.number(),
			budgetUsd: v.number(),
			days: v.number(),
			note: v.union(v.string(), v.null()),
			createdBy: v.string(),
			state: v.union(
				v.literal("open"),
				v.literal("redeemed"),
				v.literal("revoked"),
			),
			redeemedBy: v.union(v.string(), v.null()),
		}),
	),
	handler: async (ctx) => {
		const rows = await ctx.db.query("invites").order("desc").take(200);
		return rows.map((i) => ({
			inviteId: i._id,
			createdAt: i._creationTime,
			budgetUsd: i.budgetUsd,
			days: i.days,
			note: i.note ?? null,
			createdBy: i.createdBy,
			state: i.revoked
				? ("revoked" as const)
				: i.redeemedBy
					? ("redeemed" as const)
					: ("open" as const),
			redeemedBy: i.redeemedBy ?? null,
		}));
	},
});

export const revokeInvite = internalMutation({
	args: { inviteId: v.id("invites") },
	returns: v.string(),
	handler: async (ctx, args) => {
		const invite = await ctx.db.get(args.inviteId);
		if (!invite) throw new ConvexError("No such invite");
		if (invite.redeemedBy) {
			throw new ConvexError("That invite was redeemed; end the trial instead");
		}
		await ctx.db.patch(invite._id, { revoked: true });
		return "Revoked";
	},
});

export const listTrials = internalQuery({
	args: {},
	returns: v.array(
		v.object({
			trialId: v.id("trials"),
			userId: v.string(),
			budgetUsd: v.number(),
			spentUsd: v.number(),
			endsAt: v.number(),
			state: v.string(),
		}),
	),
	handler: async (ctx) => {
		const now = Date.now();
		const rows = await ctx.db.query("trials").order("desc").take(200);
		return rows.map((t) => ({
			trialId: t._id,
			userId: t.userId,
			budgetUsd: t.budgetUsd,
			spentUsd: Math.round(t.spentUsd * 10000) / 10000,
			endsAt: t.endsAt,
			state: trialBlock(t, now) ?? "active",
		}));
	},
});

export const changeTrial = internalMutation({
	args: {
		trialId: v.id("trials"),
		budgetUsd: v.optional(v.number()),
		extendDays: v.optional(v.number()),
		end: v.optional(v.boolean()),
	},
	returns: v.string(),
	handler: async (ctx, args) => {
		const trial = await ctx.db.get(args.trialId);
		if (!trial) throw new ConvexError("No such trial");
		const patch: Partial<Doc<"trials">> = {};
		if (args.budgetUsd !== undefined) {
			if (!(args.budgetUsd >= 0 && args.budgetUsd <= 500)) {
				throw new ConvexError("A budget is 0 to 500 dollars");
			}
			patch.budgetUsd = args.budgetUsd;
		}
		if (args.extendDays !== undefined) {
			if (!(args.extendDays >= 1 && args.extendDays <= 365)) {
				throw new ConvexError("Extend by 1 to 365 days");
			}
			patch.endsAt = Math.max(trial.endsAt, Date.now()) + args.extendDays * day;
		}
		if (args.end) patch.ended = true;
		await ctx.db.patch(trial._id, patch);
		return "Changed";
	},
});
