// Notes: what the tutor keeps about a learner, one per key. The learner sees and fixes them
// here; the tutor writes them through its tools (convex/tools.ts) and finds them again through
// recall (convex/recall.ts).

import { ConvexError, v } from "convex/values";
import type { Id } from "./_generated/dataModel.js";
import {
	type DatabaseReader,
	type DatabaseWriter,
	internalMutation,
	internalQuery,
	mutation,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";

const maxKey = 80;
const maxText = 1000;

/** A note's key: short, lower case, so "Exam date" and "exam date" are one note. */
export function noteKey(key: string): string {
	const k = key.trim().toLowerCase().replace(/\s+/g, " ");
	if (!k || k.length > maxKey) {
		throw new ConvexError(`A note's key is 1 to ${maxKey} characters`);
	}
	return k;
}

function noteText(text: string): string {
	const t = text.trim();
	if (!t || t.length > maxText) {
		throw new ConvexError(`A note is 1 to ${maxText} characters`);
	}
	return t;
}

const noteAt = (db: DatabaseReader, userId: string, key: string) =>
	db
		.query("notes")
		.withIndex("by_user_key", (q) => q.eq("userId", userId).eq("key", key))
		.unique();

const note = v.object({ key: v.string(), text: v.string() });

/** The learner's notes, by key. */
export const list = query({
	args: {},
	returns: v.array(note),
	handler: async (ctx) => {
		const userId = await signedIn(ctx);
		const rows = await ctx.db
			.query("notes")
			.withIndex("by_user_key", (q) => q.eq("userId", userId))
			.collect();
		return rows.map((r) => ({ key: r.key, text: r.text }));
	},
});

/** Writes a note, replacing the note with the same key. */
export const save = mutation({
	args: note.fields,
	returns: v.null(),
	handler: async (ctx, args) => {
		await write(ctx, await signedIn(ctx), args.key, args.text);
		return null;
	},
});

export const remove = mutation({
	args: { key: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const row = await noteAt(ctx.db, await signedIn(ctx), noteKey(args.key));
		if (row) await ctx.db.delete(row._id);
		return null;
	},
});

// A changed text drops its embedding; meaning search embeds it again when it needs it.
async function write(
	ctx: { db: DatabaseWriter },
	userId: string,
	key: string,
	text: string,
): Promise<Id<"notes">> {
	const k = noteKey(key);
	const t = noteText(text);
	const old = await noteAt(ctx.db, userId, k);
	if (old) {
		if (old.text !== t) {
			await ctx.db.replace(old._id, { userId, key: k, text: t });
		}
		return old._id;
	}
	return ctx.db.insert("notes", { userId, key: k, text: t });
}

export const writeFor = internalMutation({
	args: { userId: v.string(), key: v.string(), text: v.string() },
	returns: v.id("notes"),
	handler: (ctx, args) => write(ctx, args.userId, args.key, args.text),
});

export const removeFor = internalMutation({
	args: { userId: v.string(), key: v.string() },
	returns: v.boolean(),
	handler: async (ctx, args) => {
		const row = await noteAt(ctx.db, args.userId, noteKey(args.key));
		if (row) await ctx.db.delete(row._id);
		return Boolean(row);
	},
});

const found = v.object({
	_id: v.id("notes"),
	key: v.string(),
	text: v.string(),
});

/** Word search over the learner's notes, best first. */
export const byWords = internalQuery({
	args: { userId: v.string(), query: v.string(), limit: v.number() },
	returns: v.array(found),
	handler: async (ctx, args) => {
		if (!args.query.trim()) return [];
		const rows = await ctx.db
			.query("notes")
			.withSearchIndex("by_text", (q) =>
				q.search("text", args.query).eq("userId", args.userId),
			)
			.take(args.limit);
		return rows.map(({ _id, key, text }) => ({ _id, key, text }));
	},
});

/**
 * Every note of the learner with its embedding, for exact meaning search: a learner has
 * hundreds of notes, not millions, and approximate search missed most true matches.
 */
export const forMeaning = internalQuery({
	args: { userId: v.string() },
	returns: v.array(
		v.object({
			_id: v.id("notes"),
			key: v.string(),
			text: v.string(),
			embedding: v.optional(v.bytes()),
			embedModel: v.optional(v.string()),
		}),
	),
	handler: async (ctx, args) => {
		const rows = await ctx.db
			.query("notes")
			.withIndex("by_user_key", (q) => q.eq("userId", args.userId))
			.take(2000);
		return rows.map(({ _id, key, text, embedding, embedModel }) => ({
			_id,
			key,
			text,
			embedding,
			embedModel,
		}));
	},
});

/** Stores an embedding, unless the note changed since its text was embedded. */
export const setEmbedding = internalMutation({
	args: {
		id: v.id("notes"),
		text: v.string(),
		embedding: v.bytes(),
		embedModel: v.string(),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		const row = await ctx.db.get(args.id);
		if (row && row.text === args.text) {
			await ctx.db.patch(args.id, {
				embedding: args.embedding,
				embedModel: args.embedModel,
			});
		}
		return null;
	},
});
