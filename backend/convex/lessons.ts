// Lessons: start one, say something in it, read it back with the live reply, and list them.

import { vStreamArgs } from "@convex-dev/agent";
import type { ModelMessage } from "ai";
import {
	paginationOptsValidator,
	paginationResultValidator,
} from "convex/server";
import { ConvexError, v } from "convex/values";
import { components, internal } from "./_generated/api.js";
import type { Doc, Id } from "./_generated/dataModel.js";
import {
	internalMutation,
	internalQuery,
	type MutationCtx,
	mutation,
	type QueryCtx,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { checkPayer, payerFor } from "./conversations.ts";
import { sayOnce } from "./pictures.ts";
import { materialAdded, ownMaterial, textOf } from "./references.ts";
import { type Provider, provider } from "./schema.ts";
import { notesIn, shownMessages } from "./shown.ts";
import { answerAgain, endReply, stopReply, tutor } from "./tutor.ts";

const lessonOf = (ctx: QueryCtx, threadId: string) =>
	ctx.db
		.query("lessons")
		.withIndex("by_thread", (q) => q.eq("threadId", threadId))
		.unique();

/** The learner's own lesson, or an error: nobody reads or writes someone else's lesson. */
export async function ownLesson(ctx: QueryCtx, threadId: string) {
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
 * learner, and its reply is scheduled in the same transaction. Such a lesson is listed from the
 * start under `opening.title`, the step the learner agreed to or the material they study;
 * lessons.send keeps that preview. `opening.launch` marks a lesson on a material. With
 * `opening.ask` the learner speaks first: it is saved after the note and gets the reply. Without
 * `opening` the lesson waits for the learner's first message.
 */
export async function createLesson(
	ctx: MutationCtx,
	userId: string,
	payer: { provider: Provider; trial: boolean },
	opening?: {
		note: string;
		title: string;
		ask?: string;
		launch?: NonNullable<Doc<"lessons">["launch"]>;
	},
): Promise<string> {
	const { threadId } = await tutor.createThread(ctx, { userId });
	let openingMessageId: string | undefined;
	if (opening !== undefined) {
		const saved: { messageId: string } = await tutor.saveMessage(ctx, {
			threadId,
			userId,
			// Tagged like a learner's message, so recall places the notes that fit the step. A
			// material's note is not: recall would search with, embed and judge its whole text.
			message: {
				role: "user",
				content: opening.note,
				...(opening.launch
					? {}
					: { providerOptions: { flawlezz: { turn: crypto.randomUUID() } } }),
			},
			skipEmbeddings: true,
			...(opening.ask ? {} : { generate: internal.tutor.reply }),
		});
		openingMessageId = saved.messageId;
		if (opening.ask) {
			await sayOnce(
				ctx,
				{ userId, threadId },
				{ text: opening.ask },
				(message) =>
					tutor.saveMessage(ctx, {
						threadId,
						userId,
						message,
						skipEmbeddings: true,
						generate: internal.tutor.reply,
					}),
			);
		}
	}
	await ctx.db.insert("lessons", {
		userId,
		threadId,
		provider: payer.provider,
		...(payer.trial ? { trial: true } : {}),
		...(opening && openingMessageId
			? {
					openingMessageId,
					lastActivityAt: Date.now(),
					preview: previewOf(opening.title),
					...(opening.launch ? { launch: opening.launch } : {}),
				}
			: {}),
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

/**
 * How many Library texts a lesson holds, the one it was started on included. The whole text goes
 * to the model on every later turn.
 */
const mostTexts = 3;

/**
 * Saves what the learner said, with the `picture` they showed and the Library text (`material`)
 * they added, or only one of those, and schedules the tutor's reply in the same transaction.
 */
export const send = mutation({
	args: {
		threadId: v.string(),
		text: v.string(),
		picture: v.optional(v.id("pictures")),
		recordings: v.optional(v.array(v.id("recordings"))),
		material: v.optional(v.id("materials")),
	},
	returns: v.string(),
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		await checkPayer(ctx.db, lesson);
		const { material } = args;
		const added = [...(lesson.added ?? [])];
		const save = (
			message: ModelMessage,
			answered = true,
		): Promise<{ messageId: string }> =>
			tutor.saveMessage(ctx, {
				threadId: lesson.threadId,
				userId: lesson.userId,
				message,
				skipEmbeddings: true,
				...(answered ? { generate: internal.tutor.reply } : {}),
			});
		// The text goes in as a note of its own just before the message, without the tag of a
		// learner's message: recall would search with, embed and judge all of it.
		const say = async (message?: ModelMessage) => {
			if (!material && message) return await save(message);
			if (!material) throw new ConvexError("Say something first");
			const { title, note } = await addedText(ctx, lesson, material, !!message);
			const kept = await save({ role: "user", content: note }, !message);
			const said = message ? await save(message) : kept;
			added.push({ noteId: kept.messageId, messageId: said.messageId, title });
			return said;
		};
		const alone = material && !args.picture && !args.text.trim();
		const messageId = alone
			? (await say()).messageId
			: await sayOnce(ctx, lesson, args, say);
		// The preview is the learner's first message: this one in a new lesson, an earlier one
		// in a lesson from before previews were kept, so read it back from the thread.
		const preview =
			lesson.preview ??
			(await firstWords(ctx, { ...lesson, added })) ??
			added[0]?.title;
		await ctx.db.patch(lesson._id, {
			lastActivityAt: Date.now(),
			preview,
			finishedAt: undefined,
			...(added.length ? { added } : {}),
		});
		return messageId;
	},
});

/** The note that brings a text from the learner's Library into their lesson, and its title. */
async function addedText(
	ctx: QueryCtx,
	lesson: Doc<"lessons">,
	id: Id<"materials">,
	asked: boolean,
) {
	const held = (lesson.added?.length ?? 0) + (lesson.launch ? 1 : 0);
	if (held >= mostTexts) {
		throw new ConvexError("This lesson already has three texts");
	}
	const material = await ownMaterial(ctx.db, lesson.userId, id);
	if (!material) {
		throw new ConvexError("This material is not in your Library");
	}
	const { title } = material;
	const { text } = await textOf(ctx.db, id);
	return {
		title,
		note: materialAdded({ title, text }, crypto.randomUUID(), asked),
	};
}

/**
 * Marks the lesson as finished because the learner said so. It stays readable, and sending
 * something in it opens it again. Finishing twice keeps the first time.
 */
export const finish = mutation({
	args: { threadId: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		if (lesson.finishedAt === undefined) {
			await ctx.db.patch(lesson._id, { finishedAt: Date.now() });
		}
		return null;
	},
});

/**
 * Deletes the learner's lesson: at once for them, and then in steps the conversation with what
 * they drew and showed in it. What the tutor remembers about them stays, as do logged model calls
 * (convex/logs.ts). Doing it again does nothing, and someone else's lesson looks like one that is
 * gone.
 */
export const remove = mutation({
	args: { threadId: v.string() },
	returns: v.null(),
	handler: async (ctx, { threadId }) => {
		const userId = await signedIn(ctx);
		const lesson = await lessonOf(ctx, threadId);
		if (lesson?.userId !== userId) return null;
		await endReply(ctx, threadId);
		await ctx.db.delete("lessons", lesson._id);
		await ctx.scheduler.runAfter(0, internal.lessons.clear, {
			lessonId: lesson._id,
			threadId,
		});
		return null;
	},
});

/** Convex ends an action after ten minutes. */
const actionLimit = 11 * 60 * 1000;

/**
 * Deletes what a removed lesson held, a little at a time: a drawing alone can be 900 KB. A reply
 * that was under way can still save something it began, so `again` looks once more when no
 * action from before can be running.
 */
export const clear = internalMutation({
	args: {
		lessonId: v.id("lessons"),
		threadId: v.string(),
		again: v.optional(v.boolean()),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		const { lessonId, threadId } = args;
		const drawing = await ctx.db
			.query("drawings")
			.withIndex("by_lesson", (q) => q.eq("lessonId", lessonId))
			.first();
		if (drawing) await ctx.db.delete("drawings", drawing._id);
		const scenes = await ctx.db
			.query("sceneCheckpoints")
			.withIndex("by_lesson_revision", (q) => q.eq("lessonId", lessonId))
			.take(4);
		for (const scene of scenes) {
			await ctx.db.delete("sceneCheckpoints", scene._id);
		}
		const pictures = await ctx.db
			.query("pictures")
			.withIndex("by_thread", (q) => q.eq("threadId", threadId))
			.take(50);
		for (const picture of pictures) {
			await ctx.storage.delete(picture.file);
			await ctx.db.delete("pictures", picture._id);
		}
		const recalls = await ctx.db
			.query("recalls")
			.withIndex("by_thread_turn", (q) => q.eq("threadId", threadId))
			.take(50);
		for (const recall of recalls) await ctx.db.delete("recalls", recall._id);
		if (drawing || scenes.length || pictures.length || recalls.length) {
			await ctx.scheduler.runAfter(0, internal.lessons.clear, args);
		} else {
			await tutor.deleteThreadAsync(ctx, { threadId });
			if (!args.again) {
				await ctx.scheduler.runAfter(actionLimit, internal.lessons.clear, {
					...args,
					again: true,
				});
			}
		}
		return null;
	},
});

/**
 * Has the tutor answer again when its last reply in this lesson failed, without the learner
 * saying anything twice. True when a reply is on its way, also one already being written; false
 * when there is nothing to answer. Refused, like send, when nobody can pay for the turn.
 */
export const retry = mutation({
	args: { threadId: v.string() },
	returns: v.boolean(),
	handler: async (ctx, args): Promise<boolean> => {
		const lesson = await ownLesson(ctx, args.threadId);
		const answering = await answerAgain(ctx, lesson);
		if (answering) await ctx.db.patch(lesson._id, { stoppedOrder: undefined });
		return answering;
	},
});

/** Stops the tutor's reply. What was already written stays. False when it was finished. */
export const stop = mutation({
	args: { threadId: v.string(), order: v.optional(v.number()) },
	returns: v.boolean(),
	handler: async (ctx, args): Promise<boolean> => {
		const lesson = await ownLesson(ctx, args.threadId);
		const stoppedOrder = await stopReply(ctx, lesson, args.order);
		if (stoppedOrder === null) return false;
		await ctx.db.patch(lesson._id, { stoppedOrder });
		return true;
	},
});

/**
 * A page of the lesson's messages plus, through streamArgs, the reply still being written, both
 * cut to what the learner may see. Each turn of the tutor is one row, however many tools it
 * used. A row with a `question` may have no text of its own; its `parts` also spell the question
 * out, and `text` does not. A lesson started from the home screen begins with the tutor's
 * message: nothing of the learner's comes before it.
 */
export const messages = query({
	args: {
		threadId: v.string(),
		paginationOpts: paginationOptsValidator,
		streamArgs: vStreamArgs,
	},
	handler: async (ctx, args) => {
		const lesson = await ownLesson(ctx, args.threadId);
		return await shownMessages(ctx, lesson, args);
	},
});

const PREVIEW_CHARS = 80;
const NAME_CHARS = 120;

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

/**
 * The preview of the learner's first message in the lesson, or null if they said nothing. The
 * app's hidden notes are user messages too, but not the learner's.
 */
async function firstWords(ctx: QueryCtx, lesson: Doc<"lessons">) {
	const notes = notesIn(lesson);
	const { page } = await readThread(ctx, lesson.threadId, "asc", 10);
	const first = page.find(
		(m) => !notes.has(m._id) && m.message?.role === "user" && m.text,
	);
	return first?.text ? previewOf(first.text) : null;
}

const lessonSummary = v.object({
	threadId: v.string(),
	provider: v.union(provider, v.literal("trial")),
	lastActivityAt: v.number(),
	preview: v.union(v.string(), v.null()),
	finished: v.boolean(),
});
type LessonSummary = typeof lessonSummary.type;

/**
 * What a lesson from before lastActivityAt existed says about itself, read from its thread:
 * when the learner last spoke and their first words, or null if nobody spoke in it.
 */
async function fromThread(
	ctx: QueryCtx,
	lesson: Doc<"lessons">,
): Promise<{ lastActivityAt: number; preview: string | null } | null> {
	const notes = notesIn(lesson);
	const latest = (
		await readThread(ctx, lesson.threadId, "desc", 10)
	).page.filter((m) => !notes.has(m._id));
	if (latest.length === 0) return null;
	const spoke = latest.find((m) => m.message?.role === "user") ?? latest[0];
	return {
		lastActivityAt: spoke?._creationTime ?? 0,
		preview: lesson.preview ?? (await firstWords(ctx, lesson)),
	};
}

/** The lesson as a list shows it, or null when nobody spoke in it. */
async function summaryOf(
	ctx: QueryCtx,
	lesson: Doc<"lessons">,
): Promise<LessonSummary | null> {
	const shown =
		lesson.lastActivityAt === undefined
			? await fromThread(ctx, lesson)
			: {
					lastActivityAt: lesson.lastActivityAt,
					preview: lesson.preview ?? null,
				};
	return (
		shown && {
			threadId: lesson.threadId,
			provider: lesson.trial ? "trial" : lesson.provider,
			...shown,
			finished: lesson.finishedAt !== undefined,
		}
	);
}

/**
 * The signed-in learner's lessons whose name has the words in `text`, best match first. The last
 * word may be unfinished, so it can run while they type.
 */
export const search = query({
	args: { text: v.string() },
	returns: v.array(lessonSummary),
	handler: async (ctx, { text }) => {
		const userId = await signedIn(ctx);
		// Convex takes 16 words at most, and splits them at more than spaces.
		const words = (
			text.slice(0, NAME_CHARS).match(/[\p{L}\p{M}\p{N}]+/gu) ?? []
		)
			.slice(0, 16)
			.join(" ");
		if (!words) return [];
		const found = await ctx.db
			.query("lessons")
			.withSearchIndex("by_preview", (q) =>
				q.search("preview", words).eq("userId", userId),
			)
			.take(30);
		const shown = await Promise.all(found.map((l) => summaryOf(ctx, l)));
		return shown.filter((l) => l !== null);
	},
});

/** Names a lesson. Its first message named it until then. */
export const rename = mutation({
	args: { threadId: v.string(), name: v.string() },
	returns: v.null(),
	handler: async (ctx, { threadId, name }) => {
		const lesson = await ownLesson(ctx, threadId);
		const preview = name.replace(/\s+/g, " ").trim();
		if (!preview || Array.from(preview).length > NAME_CHARS) {
			throw new ConvexError(`A name is 1 to ${NAME_CHARS} characters`);
		}
		await ctx.db.patch("lessons", lesson._id, { preview });
		return null;
	},
});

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
			result.page.map((lesson) => summaryOf(ctx, lesson)),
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
