// Private checkpoints of a lesson's editable scene. The app owns the scene and its format; here
// it is an opaque string, saved whole under a revision that counts up from 1 in each lesson.

import { ConvexError, v } from "convex/values";
import type { Id } from "./_generated/dataModel.js";
import {
	type DatabaseReader,
	type MutationCtx,
	mutation,
	query,
} from "./_generated/server.js";
import { ownLesson } from "./lessons.ts";

/**
 * What a lesson keeps. `sceneBytes` is the scene's size in UTF-8 and leaves room under Convex's
 * 1 MiB per row. `checkpoints` is how many of the newest checkpoints stay; older ones are deleted
 * as new ones are saved.
 */
export const limits = { sceneBytes: 262_144, checkpoints: 50 };

const operationPattern = /^[A-Za-z0-9_-]{8,64}$/;

function checkSave(args: {
	expectedRevision: number;
	operationId: string;
	scene: string;
}): void {
	if (
		!Number.isSafeInteger(args.expectedRevision) ||
		args.expectedRevision < 0
	) {
		throw new ConvexError("An expected revision is a whole number from 0");
	}
	if (!operationPattern.test(args.operationId)) {
		throw new ConvexError(
			"An operation id is 8 to 64 letters, digits, dashes or underscores",
		);
	}
	const bytes = new TextEncoder().encode(args.scene).length;
	if (bytes === 0 || bytes > limits.sceneBytes) {
		throw new ConvexError(`A scene is 1 to ${limits.sceneBytes} bytes`);
	}
}

const latest = (db: DatabaseReader, lessonId: Id<"lessons">) =>
	db
		.query("sceneCheckpoints")
		.withIndex("by_lesson_revision", (q) => q.eq("lessonId", lessonId))
		.order("desc")
		.first();

/** Deletes the checkpoint that `revision` pushes out; each save adds one, so one is enough. */
async function dropOldest(
	ctx: MutationCtx,
	lessonId: Id<"lessons">,
	revision: number,
) {
	const old = await ctx.db
		.query("sceneCheckpoints")
		.withIndex("by_lesson_revision", (q) =>
			q.eq("lessonId", lessonId).eq("revision", revision - limits.checkpoints),
		)
		.unique();
	if (old) await ctx.db.delete("sceneCheckpoints", old._id);
}

/** The newest checkpoint of the learner's own lesson, or null when none was saved. */
export const load = query({
	args: { threadId: v.string() },
	returns: v.union(
		v.object({ revision: v.number(), scene: v.string() }),
		v.null(),
	),
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		const checkpoint = await latest(ctx.db, lesson._id);
		return (
			checkpoint && { revision: checkpoint.revision, scene: checkpoint.scene }
		);
	},
});

/**
 * Appends a checkpoint to the learner's own lesson when `expectedRevision` is still its newest
 * revision, 0 before the first save, and returns the new revision. Otherwise nothing is saved and
 * `conflict` is true, with the newest revision: keep the local draft, `load`, and reconcile.
 *
 * The app makes a new `operationId` (a random id) for each save and sends the same arguments on
 * every retry. A retry returns the revision it first saved, also when newer ones exist since.
 * Once that checkpoint is among the deleted ones, a retry is a conflict; it never saves twice.
 */
export const save = mutation({
	args: {
		threadId: v.string(),
		expectedRevision: v.number(),
		operationId: v.string(),
		scene: v.string(),
	},
	returns: v.object({ revision: v.number(), conflict: v.boolean() }),
	handler: async (ctx, args) => {
		const { _id: lessonId } = await ownLesson(ctx, args.threadId);
		checkSave(args);
		const { expectedRevision, operationId, scene } = args;
		const saved = await ctx.db
			.query("sceneCheckpoints")
			.withIndex("by_lesson_operation", (q) =>
				q.eq("lessonId", lessonId).eq("operationId", operationId),
			)
			.unique();
		if (saved) {
			if (saved.revision !== expectedRevision + 1 || saved.scene !== scene) {
				throw new ConvexError("That operation id was used for another save");
			}
			return { revision: saved.revision, conflict: false };
		}
		const current = (await latest(ctx.db, lessonId))?.revision ?? 0;
		if (current !== expectedRevision) {
			return { revision: current, conflict: true };
		}
		const revision = current + 1;
		await ctx.db.insert("sceneCheckpoints", {
			lessonId,
			revision,
			operationId,
			scene,
		});
		await dropOldest(ctx, lessonId, revision);
		return { revision, conflict: false };
	},
});
