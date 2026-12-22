// The learner's short profile, which stays in the tutor's instructions, and the switch for
// memory's helper calls.

import { ConvexError, v } from "convex/values";
import {
	type DatabaseReader,
	type DatabaseWriter,
	internalMutation,
	internalQuery,
	mutation,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";

const profileOf = (db: DatabaseReader, userId: string) =>
	db
		.query("profiles")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.unique();

const fields = {
	goal: v.optional(v.string()),
	examDate: v.optional(v.string()),
};

const shown = v.object({
	goal: v.union(v.string(), v.null()),
	examDate: v.union(v.string(), v.null()),
	helpers: v.boolean(),
});

const show = (p: Awaited<ReturnType<typeof profileOf>>) => ({
	goal: p?.goal ?? null,
	examDate: p?.examDate ?? null,
	helpers: !p?.helpersOff,
});

export const get = query({
	args: {},
	returns: shown,
	handler: async (ctx) => show(await profileOf(ctx.db, await signedIn(ctx))),
});

export const ofUser = internalQuery({
	args: { userId: v.string() },
	returns: shown,
	handler: async (ctx, args) => show(await profileOf(ctx.db, args.userId)),
});

async function patch(
	db: DatabaseWriter,
	userId: string,
	change: { goal?: string; examDate?: string; helpersOff?: boolean },
) {
	if (change.goal !== undefined && change.goal.length > 300) {
		throw new ConvexError("A goal is at most 300 characters");
	}
	if (
		change.examDate !== undefined &&
		change.examDate !== "" &&
		!/^\d{4}-\d{2}-\d{2}$/.test(change.examDate)
	) {
		throw new ConvexError("An exam date is written as YYYY-MM-DD");
	}
	const old = await profileOf(db, userId);
	// An empty string clears a field.
	const pick = (next: string | undefined, was: string | undefined) =>
		next === undefined ? was : next || undefined;
	const row = {
		userId,
		goal: pick(change.goal, old?.goal),
		examDate: pick(change.examDate, old?.examDate),
		helpersOff: change.helpersOff ?? old?.helpersOff,
	};
	if (old) await db.replace(old._id, row);
	else await db.insert("profiles", row);
}

/** Sets the learner's goal or exam date; an empty string clears one. */
export const set = mutation({
	args: fields,
	returns: v.null(),
	handler: async (ctx, args) => {
		await patch(ctx.db, await signedIn(ctx), args);
		return null;
	},
});

export const setFor = internalMutation({
	args: { userId: v.string(), ...fields },
	returns: v.null(),
	handler: async (ctx, { userId, ...change }) => {
		await patch(ctx.db, userId, change);
		return null;
	},
});

/**
 * Turns memory's helper calls on or off. Off, a lesson on the learner's own key makes no
 * embedding or judge calls: no notes are recalled by themselves, and the recall tool searches
 * by words only.
 */
export const setHelpers = mutation({
	args: { on: v.boolean() },
	returns: v.null(),
	handler: async (ctx, args) => {
		await patch(ctx.db, await signedIn(ctx), { helpersOff: !args.on });
		return null;
	},
});

/** The profile as a section of the tutor's instructions, or "" when there is none. */
export function profileSection(p: {
	goal: string | null;
	examDate: string | null;
}): string {
	const lines = [
		p.goal && `- Goal: ${p.goal}`,
		p.examDate && `- Exam date: ${p.examDate}`,
	].filter(Boolean);
	return lines.length ? `About this learner:\n${lines.join("\n")}` : "";
}
