// The home chat: where the learner lands between lessons. Each visit the app opens on purpose
// is a fresh thread; the tutor opens it from a note of what it knows about the learner, then
// proposes a next step and plans with them. The learner starts the proposed lesson themselves,
// with startLesson; the tutor never starts one, and nothing here grades anything.

import { listUIMessages, vStreamArgs } from "@convex-dev/agent";
import { paginationOptsValidator } from "convex/server";
import { ConvexError, v } from "convex/values";
import { components, internal } from "./_generated/api.js";
import type { Doc } from "./_generated/dataModel.js";
import {
	internalMutation,
	mutation,
	type QueryCtx,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { checkPayer, payerFor } from "./conversations.ts";
import { createLesson } from "./lessons.ts";
import { profileSection } from "./profile.ts";
import { described, documentsIn } from "./references.ts";
import { said, say } from "./saying.ts";
import { provider } from "./schema.ts";
import { notesIn, shownMessages, shownTurn, spelledOut } from "./shown.ts";
import { answerAgain, stopReply, tutor } from "./tutor.ts";

const visitOf = (ctx: QueryCtx, threadId: string) =>
	ctx.db
		.query("homeVisits")
		.withIndex("by_thread", (q) => q.eq("threadId", threadId))
		.unique();

/** The learner's own visit, or an error: nobody reads or writes someone else's home chat. */
async function ownVisit(ctx: QueryCtx, threadId: string) {
	const userId = await signedIn(ctx);
	const visit = await visitOf(ctx, threadId);
	if (!visit || visit.userId !== userId) {
		throw new ConvexError("This home chat is not yours");
	}
	return visit;
}

// How much of the learner's context goes in a visit's opening note.
const most = {
	notes: 40,
	due: 8,
	lessons: 3,
	materials: 10,
	lines: 6,
	chars: 300,
};

const day = 24 * 60 * 60 * 1000;

function ago(ms: number): string {
	const minutes = Math.round(ms / 60_000);
	if (minutes < 60) return `${Math.max(1, minutes)} minutes`;
	const hours = Math.round(minutes / 60);
	if (hours < 36) return `${hours} hours`;
	return `${Math.round(ms / day)} days`;
}

/**
 * One line of a message, at most `most.chars` code points with the ellipsis. It counts code
 * points, so a cut never splits a surrogate pair (an emoji, say) into half a character.
 */
export function cut(text: string): string {
	const chars = Array.from(text.replace(/\s+/g, " ").trim());
	return chars.length > most.chars
		? `${chars.slice(0, most.chars - 1).join("")}…`
		: chars.join("");
}

// Saved rows read to find how a conversation ended: a turn is one row per tool step and more.
const endRows = 40;

/**
 * The end of a thread, oldest first, as "Learner:" and "You:" lines, without the app's notes. A question
 * the tutor put on screen is a line of its own.
 */
async function endOf(
	ctx: QueryCtx,
	conversation: { threadId: string } & Parameters<typeof notesIn>[0],
) {
	const notes = notesIn(conversation);
	const { page } = await listUIMessages(ctx, components.agent, {
		threadId: conversation.threadId,
		paginationOpts: { numItems: endRows, cursor: null },
	});
	const said = page
		.filter((m) => !notes.has(m.id))
		.map(shownTurn)
		.flatMap(({ role, text, question, _creationTime: at }) => [
			...(text.trim()
				? [{ at, line: `${role === "user" ? "Learner" : "You"}: ${cut(text)}` }]
				: []),
			...(question
				? [{ at, line: `You asked on screen: ${cut(spelledOut(question))}` }]
				: []),
		])
		.slice(-most.lines);
	return { at: said.at(-1)?.at, lines: said.map((s) => s.line) };
}

/**
 * What the tutor knows about the learner as the visit opens, written as a note from the app:
 * the profile, the notes it kept, ideas due for review, and how recent lessons and the last
 * visit ended. It is built once, when the visit opens, so every turn of the visit sees the
 * same note and a reconnect does not change it.
 */
export async function openingNote(
	ctx: QueryCtx,
	userId: string,
	now: number,
): Promise<string> {
	const db = ctx.db;
	const profile = await db
		.query("profiles")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.unique();
	const notes = await db
		.query("notes")
		.withIndex("by_user_key", (q) => q.eq("userId", userId))
		.take(most.notes);
	const due = await db
		.query("ideas")
		.withIndex("by_user_due", (q) => q.eq("userId", userId).lte("due", now))
		.take(most.due);
	const lessons = await db
		.query("lessons")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.order("desc")
		.take(most.lessons);
	const materials = await db
		.query("materials")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.order("desc")
		.take(most.materials);
	const lastVisit = await db
		.query("homeVisits")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.order("desc")
		.first();

	const sections: string[] = [
		`(Note from the app, not from the learner: they opened the home screen. Today is ${new Date(now).toISOString().slice(0, 10)}.)`,
	];
	const about = profileSection({
		goal: profile?.goal ?? null,
		examDate: profile?.examDate ?? null,
	});
	if (about) sections.push(about);
	if (notes.length) {
		sections.push(
			[
				"Your notes about them:",
				...notes.map((n) => `- ${n.key}: ${n.text}`),
			].join("\n"),
		);
	}
	if (due.length) {
		sections.push(
			[
				"Ideas due for review:",
				...due.map((i) => `- ${i.name} (due ${ago(now - i.due)} ago)`),
			].join("\n"),
		);
	}
	if (materials.length) {
		sections.push(
			[
				"In their Library, newest first:",
				...materials.map((m) => `- ${described(m)}`),
			].join("\n"),
		);
	}
	const ended = await Promise.all(
		lessons.map(async (l) => ({
			started: l._creationTime,
			finished: l.finishedAt !== undefined,
			// A lesson started from home opens on the app's note, which the learner never said.
			...(await endOf(ctx, l)),
		})),
	);
	const spoken = ended.filter((l) => l.lines.length);
	if (spoken.length) {
		sections.push(
			[
				"Recent lessons, newest first, and how each ended:",
				...spoken.map((l) =>
					[
						`- Started ${ago(now - l.started)} ago${l.finished ? ", and they finished it" : ""}:`,
						...l.lines.map((x) => `  ${x}`),
					].join("\n"),
				),
			].join("\n"),
		);
	}
	if (lastVisit) {
		const last = await endOf(ctx, lastVisit);
		if (last.lines.length && last.at) {
			sections.push(
				[
					`The last home visit, ${ago(now - last.at)} ago, ended:`,
					...last.lines,
				].join("\n"),
			);
		}
	}
	if (sections.length === 1) {
		sections.push(
			"You know nothing about them yet: this is their first visit.",
		);
	}
	return sections.join("\n\n");
}

const visitKeyPattern = /^[A-Za-z0-9_-]{8,64}$/;

/**
 * Opens a home visit and has the tutor ask what the learner wants to work on. The app
 * makes a new `visitKey` (a random id) each time the learner comes to the home screen on
 * purpose, and sends the same key again on a reconnect or retry: the same key returns the same
 * visit, with no second greeting. `provider` picks the key that answers, as in lessons.start;
 * a reconnect keeps the visit's first choice.
 */
export const open = mutation({
	args: {
		visitKey: v.string(),
		provider: v.union(provider, v.literal("trial")),
	},
	returns: v.object({ threadId: v.string(), fresh: v.boolean() }),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		if (!visitKeyPattern.test(args.visitKey)) {
			throw new ConvexError(
				"A visit key is 8 to 64 letters, digits, dashes or underscores",
			);
		}
		const again = await ctx.db
			.query("homeVisits")
			.withIndex("by_user_visit", (q) =>
				q.eq("userId", userId).eq("visitKey", args.visitKey),
			)
			.unique();
		if (again) return { threadId: again.threadId, fresh: false };

		const payer = await payerFor(ctx.db, userId, args.provider);
		const note = await openingNote(ctx, userId, Date.now());
		const { threadId } = await tutor.createThread(ctx, { userId });
		// The note is the prompt of the tutor's first turn. It carries no turn tag, so recall
		// adds no notes to it: it already holds them.
		const { messageId }: { messageId: string } = await tutor.saveMessage(ctx, {
			threadId,
			userId,
			message: { role: "user", content: note },
			skipEmbeddings: true,
			generate: internal.tutor.reply,
		});
		await ctx.db.insert("homeVisits", {
			userId,
			visitKey: args.visitKey,
			threadId,
			provider: payer.provider,
			...(payer.trial ? { trial: true } : {}),
			openingMessageId: messageId,
		});
		return { threadId, fresh: true };
	},
});

/** Saves what the learner said in the home chat, as lessons.send does, and schedules the reply. */
export const send = mutation({
	args: { threadId: v.string(), ...said },
	returns: v.string(),
	handler: async (ctx, args) => {
		const visit = await ownVisit(ctx, args.threadId);
		await checkPayer(ctx.db, visit);
		const { messageId, added } = await say(
			ctx,
			visit,
			args,
			(message, answered) =>
				tutor.saveMessage(ctx, {
					threadId: visit.threadId,
					userId: visit.userId,
					message,
					skipEmbeddings: true,
					...(answered ? { generate: internal.tutor.reply } : {}),
				}),
		);
		if (added.length) await ctx.db.patch(visit._id, { added });
		return messageId;
	},
});

/**
 * Has the tutor answer again when its last reply in this visit failed, the greeting included,
 * as lessons.retry does.
 */
export const retry = mutation({
	args: { threadId: v.string() },
	returns: v.boolean(),
	handler: async (ctx, args): Promise<boolean> => {
		const visit = await ownVisit(ctx, args.threadId);
		const answering = await answerAgain(ctx, visit);
		if (answering) await ctx.db.patch(visit._id, { stoppedOrder: undefined });
		return answering;
	},
});

/** Stops the tutor's reply in this visit, as lessons.stop does. */
export const stop = mutation({
	args: { threadId: v.string(), order: v.optional(v.number()) },
	returns: v.boolean(),
	handler: async (ctx, args): Promise<boolean> => {
		const visit = await ownVisit(ctx, args.threadId);
		const stoppedOrder = await stopReply(ctx, visit, args.order);
		if (stoppedOrder === null) return false;
		await ctx.db.patch(visit._id, { stoppedOrder });
		return true;
	},
});

/**
 * A page of the visit's messages plus, through streamArgs, the reply still being written, in
 * the same shape as lessons.messages. The app's opening note is left out.
 */
export const messages = query({
	args: {
		threadId: v.string(),
		paginationOpts: paginationOptsValidator,
		streamArgs: vStreamArgs,
	},
	handler: async (ctx, args) => {
		const visit = await ownVisit(ctx, args.threadId);
		return await shownMessages(ctx, visit, args);
	},
});

const step = { title: v.string(), why: v.string() };
const pick = v.object({
	...step,
	minutes: v.optional(v.number()),
	scope: v.optional(v.string()),
});
type Pick = typeof pick.type;

/**
 * What the tutor last proposed in this visit, or null before it proposed anything: one pick
 * and at most two alternatives, for the app to show with a Start button. `proposalId` names
 * this proposal; it changes each time the tutor proposes again. Start is startLesson with it;
 * the learner presses it, the tutor never does.
 */
export const next = query({
	args: { threadId: v.string() },
	returns: v.union(
		v.object({
			proposalId: v.string(),
			pick,
			alternatives: v.array(v.object(step)),
		}),
		v.null(),
	),
	handler: async (ctx, args) => {
		const { proposal } = await ownVisit(ctx, args.threadId);
		if (!proposal) return null;
		const { id, ...shown } = proposal;
		return { proposalId: id, ...shown };
	},
});

export const propose = internalMutation({
	args: {
		threadId: v.string(),
		proposal: v.object({ pick, alternatives: v.array(v.object(step)) }),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		const visit: Doc<"homeVisits"> | null = await visitOf(ctx, args.threadId);
		if (!visit) throw new ConvexError("No such home visit");
		await ctx.db.patch(visit._id, {
			proposal: {
				id: crypto.randomUUID(),
				pick: args.proposal.pick,
				alternatives: args.proposal.alternatives.slice(0, 2),
			},
		});
		return null;
	},
});

/**
 * The app's note a lesson started from the home screen opens on: the step the learner agreed
 * to, as the tutor proposed it, and which documents they brought. It holds no more of the home
 * chat, and it speaks for the app, never as the learner.
 */
export function lessonOpening(
	step: Pick,
	documents: Doc<"materials">[] = [],
): string {
	return [
		"(Note from the app, not from the learner: they pressed Start on the step you agreed on the home screen. Open the lesson on it now, in one short line, then your first question.)",
		`Step: ${step.title}`,
		`Why now: ${step.why}`,
		...(step.minutes
			? [`Time: about ${step.minutes} minutes; keep the lesson to it.`]
			: []),
		...(step.scope ? [`Scope: ${step.scope}`] : []),
		...(documents.length
			? [
					"Documents they gave you on the home screen. Read what this step needs before you teach from one:",
					...documents.map((d) => `- ${described(d)}`),
				]
			: []),
	].join("\n");
}

/**
 * Starts the lesson the tutor proposed in this visit, when the learner presses Start. The
 * tutor opens it on the agreed pick, so the learner need not say anything first. It runs on the
 * visit's own key or trial. Pressing Start again on the same proposal, as on a double tap or a
 * retry after a lost response, returns the same lesson: no second message, reply or charge.
 * A proposal the tutor has since replaced, and one it never made, is refused with
 * "Proposal changed": the app shows the new one and the learner presses Start again.
 */
export const startLesson = mutation({
	args: { threadId: v.string(), proposalId: v.string() },
	returns: v.object({ threadId: v.string() }),
	handler: async (ctx, args) => {
		const visit = await ownVisit(ctx, args.threadId);
		// A Start that already went through stands, even if the tutor proposed again since.
		const started = visit.starts?.find((s) => s.proposalId === args.proposalId);
		// Unless the learner deleted that lesson: then they want it anew.
		if (
			started &&
			(await ctx.db
				.query("lessons")
				.withIndex("by_thread", (q) => q.eq("threadId", started.threadId))
				.unique())
		) {
			return { threadId: started.threadId };
		}
		const { proposal } = visit;
		if (!proposal || proposal.id !== args.proposalId) {
			throw new ConvexError("Proposal changed");
		}
		const payer = await payerFor(
			ctx.db,
			visit.userId,
			visit.trial ? "trial" : visit.provider,
		);
		const threadId = await createLesson(ctx, visit.userId, payer, {
			note: lessonOpening(proposal.pick, await documentsIn(ctx.db, visit)),
			title: proposal.pick.title,
		});
		await ctx.db.patch(visit._id, {
			starts: [
				...(visit.starts ?? []).filter((s) => s !== started),
				{ proposalId: proposal.id, threadId },
			],
		});
		return { threadId };
	},
});
