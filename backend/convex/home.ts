// The home chat: where the learner lands between lessons. Each visit the app opens on purpose
// is a fresh thread; the tutor opens it from a note of what it knows about the learner, then
// proposes a next step and plans with them. The learner starts a lesson themselves, with
// lessons.start; nothing here starts one or grades anything.

import { listUIMessages, syncStreams, vStreamArgs } from "@convex-dev/agent";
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
import { checkTrial, payerFor } from "./conversations.ts";
import { profileSection } from "./profile.ts";
import { provider } from "./schema.ts";
import { tutor } from "./tutor.ts";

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
const most = { notes: 40, due: 8, lessons: 3, lines: 6, chars: 300 };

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

/** The end of a thread, oldest first, as "Learner:" and "You:" lines, without `skip`. */
async function endOf(ctx: QueryCtx, threadId: string, skip?: string) {
	const { page } = await ctx.runQuery(
		components.agent.messages.listMessagesByThreadId,
		{
			threadId,
			order: "desc",
			excludeToolMessages: true,
			paginationOpts: { numItems: most.lines + 1, cursor: null },
		},
	);
	const said = page.filter(
		(m) =>
			m._id !== skip &&
			m.text?.trim() &&
			(m.message?.role === "user" || m.message?.role === "assistant"),
	);
	return {
		at: said[0]?._creationTime,
		lines: said
			.slice(0, most.lines)
			.reverse()
			.map(
				(m) =>
					`${m.message?.role === "user" ? "Learner" : "You"}: ${cut(m.text ?? "")}`,
			),
	};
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
	const ended = await Promise.all(
		lessons.map(async (l) => ({
			started: l._creationTime,
			...(await endOf(ctx, l.threadId)),
		})),
	);
	const spoken = ended.filter((l) => l.lines.length);
	if (spoken.length) {
		sections.push(
			[
				"Recent lessons, newest first, and how each ended:",
				...spoken.map((l) =>
					[
						`- Started ${ago(now - l.started)} ago:`,
						...l.lines.map((x) => `  ${x}`),
					].join("\n"),
				),
			].join("\n"),
		);
	}
	if (lastVisit) {
		const last = await endOf(
			ctx,
			lastVisit.threadId,
			lastVisit.openingMessageId,
		);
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
 * Opens a home visit and has the tutor greet the learner with a proposed next step. The app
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

/** Saves what the learner said in the home chat and schedules the tutor's reply. */
export const send = mutation({
	args: { threadId: v.string(), text: v.string() },
	returns: v.string(),
	handler: async (ctx, args) => {
		const visit = await ownVisit(ctx, args.threadId);
		const text = args.text.trim();
		if (!text) {
			throw new ConvexError("Say something first");
		}
		await checkTrial(ctx.db, visit);
		const { messageId }: { messageId: string } = await tutor.saveMessage(ctx, {
			threadId: visit.threadId,
			userId: visit.userId,
			// The same turn tag as lessons.send, so recall places notes after this message.
			message: {
				role: "user",
				content: text,
				providerOptions: { flawlezz: { turn: crypto.randomUUID() } },
			},
			skipEmbeddings: true,
			generate: internal.tutor.reply,
		});
		return messageId;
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
		const page = await listUIMessages(ctx, components.agent, {
			threadId: visit.threadId,
			paginationOpts: args.paginationOpts,
		});
		const streams = await syncStreams(ctx, components.agent, {
			threadId: visit.threadId,
			streamArgs: args.streamArgs,
		});
		return {
			...page,
			page: page.page.filter((m) => m.id !== visit.openingMessageId),
			streams,
		};
	},
});

const step = { title: v.string(), why: v.string() };
const proposal = v.object({
	pick: v.object({ ...step, minutes: v.optional(v.number()) }),
	alternatives: v.array(v.object(step)),
});

/**
 * What the tutor last proposed in this visit, or null before it proposed anything: one pick
 * and at most two alternatives, for the app to show with a Start button. Start is
 * lessons.start; the learner presses it, the tutor never does.
 */
export const next = query({
	args: { threadId: v.string() },
	returns: v.union(proposal, v.null()),
	handler: async (ctx, args) =>
		(await ownVisit(ctx, args.threadId)).proposal ?? null,
});

export const propose = internalMutation({
	args: { threadId: v.string(), proposal },
	returns: v.null(),
	handler: async (ctx, args) => {
		const visit: Doc<"homeVisits"> | null = await visitOf(ctx, args.threadId);
		if (!visit) throw new ConvexError("No such home visit");
		await ctx.db.patch(visit._id, {
			proposal: {
				pick: args.proposal.pick,
				alternatives: args.proposal.alternatives.slice(0, 2),
			},
		});
		return null;
	},
});
