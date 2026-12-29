// The drawings of a lesson, so they follow the learner to another device. The app owns their
// format and merges two versions of them; here they are an opaque string under a revision that
// counts up from 1. The tutor never reads them: it sees a drawing only when the learner sends one.

import { ConvexError, v } from "convex/values";
import type { Id } from "./_generated/dataModel.js";
import { type DatabaseReader, mutation, query } from "./_generated/server.js";
import { ownLesson } from "./lessons.ts";

/** The size of a lesson's drawings in UTF-8, which leaves room under Convex's 1 MiB per row. */
export const limits = { bookBytes: 900_000 };

const kept = (db: DatabaseReader, lessonId: Id<"lessons">) =>
	db
		.query("drawings")
		.withIndex("by_lesson", (q) => q.eq("lessonId", lessonId))
		.unique();

/** The drawings of the learner's own lesson, or null when none were saved. */
export const load = query({
	args: { threadId: v.string() },
	returns: v.union(
		v.object({ revision: v.number(), book: v.string() }),
		v.null(),
	),
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		const row = await kept(ctx.db, lesson._id);
		return row && { revision: row.revision, book: row.book };
	},
});

/**
 * Replaces the drawings of the learner's own lesson when `expectedRevision` is still the newest,
 * 0 before the first save, and returns the new revision. Otherwise another device saved first:
 * nothing changes and `conflict` is true. `load` then, merge, and save on that revision.
 *
 * Saving what is already there succeeds without a new revision, so a save whose answer was lost
 * can be repeated.
 */
export const save = mutation({
	args: {
		threadId: v.string(),
		expectedRevision: v.number(),
		book: v.string(),
	},
	returns: v.object({ revision: v.number(), conflict: v.boolean() }),
	handler: async (ctx, { threadId, expectedRevision, book }) => {
		const { _id: lessonId } = await ownLesson(ctx, threadId);
		const bytes = new TextEncoder().encode(book).length;
		if (bytes === 0 || bytes > limits.bookBytes) {
			throw new ConvexError(`Drawings are 1 to ${limits.bookBytes} bytes`);
		}
		const row = await kept(ctx.db, lessonId);
		const current = row?.revision ?? 0;
		if (row?.book === book) return { revision: current, conflict: false };
		if (current !== expectedRevision) {
			return { revision: current, conflict: true };
		}
		const revision = current + 1;
		if (row) await ctx.db.patch("drawings", row._id, { revision, book });
		else await ctx.db.insert("drawings", { lessonId, revision, book });
		return { revision, conflict: false };
	},
});
