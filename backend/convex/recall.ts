// Notes recall. Before the tutor answers a learner message, a word search and an exact meaning
// search find candidate notes, fused by rank; a cheap judge keeps at most three, and they are
// placed after the message. With few notes there is nothing to search or choose. Every later turn places the same text after that message again,
// so the context stays the same from turn to turn and a note still in context is not recalled
// twice. Based on earlier research: notes after the message beat notes in the instructions,
// approximate vector search missed most true matches, and changing the start of the prompt
// breaks the provider's cache.
//
// The same context handler keeps a lesson's study material in view: the Agent sends only a
// thread's latest messages, and the material stands in the first one.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import type { ContextHandler } from "@convex-dev/agent";
import { embedMany, generateText, type ModelMessage, Output } from "ai";
import { v } from "convex/values";
import { z } from "zod";
import { components, internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import {
	type ActionCtx,
	internalMutation,
	internalQuery,
} from "./_generated/server.js";
import type { Conversation } from "./conversations.ts";
import { required } from "./env.ts";
import { openKey } from "./keys.ts";
import { embedModel, judgeModel } from "./models.ts";
import { withPagesInView } from "./pagesInView.ts";
import { turnOf, withVoice } from "./recordings.ts";
import type { Provider } from "./schema.ts";
import { scriptedEmbed, scriptedJudge } from "./scripted.ts";
import { reportedCost } from "./usage.ts";

type Ctx = Pick<ActionCtx, "runQuery" | "runMutation">;
type Found = { _id: Id<"notes">; key: string; text: string };
type Embedder = NonNullable<ReturnType<typeof embedModel>>;
type Stored = Found & { embedding?: ArrayBuffer; embedModel?: string };
type Recalled = { turn: string; kept: Id<"notes">[]; text: string };

/** Records a helper call's tokens and cost, charged to the lesson's trial if it has one. */
type Meter = (
	kind: "judge" | "embed" | "index",
	model: string,
	usage: {
		inputTokens?: number | undefined;
		outputTokens?: number | undefined;
	},
	providerMetadata?: unknown,
) => Promise<void>;

/** Memory's helper models for a lesson, or null when the learner turned helpers off. */
export type Helpers = {
	judge: LanguageModelV4;
	embed: Embedder | null;
	meter: Meter;
};

export async function helpersFor(
	ctx: Ctx,
	lesson: {
		userId: string;
		threadId: string;
		provider: Provider;
		trial?: boolean;
	},
): Promise<Helpers | null> {
	const trial = Boolean(lesson.trial);
	const meter: Meter = async (kind, model, usage, providerMetadata) => {
		await ctx.runMutation(internal.usage.record, {
			userId: lesson.userId,
			threadId: lesson.threadId,
			kind,
			provider: lesson.provider,
			model,
			inputTokens: usage.inputTokens ?? 0,
			outputTokens: usage.outputTokens ?? 0,
			costUsd: reportedCost(providerMetadata),
			trial,
		});
	};
	if (process.env.TUTOR_SCRIPT === "1") {
		return trial || (await helpersOn(ctx, lesson.userId))
			? { judge: scriptedJudge([1, 2, 3]), embed: scriptedEmbed, meter }
			: null;
	}
	// Helpers run on the key that pays for the lesson: on a trial our key, always on; on the
	// learner's own key theirs, and they can turn them off.
	if (trial) {
		const key = required("HOSTED_OPENROUTER_API_KEY");
		return {
			judge: judgeModel("openrouter", key),
			embed: embedModel("openrouter", key),
			meter,
		};
	}
	if (!(await helpersOn(ctx, lesson.userId))) return null;
	const key = await openKey(ctx, lesson.userId, lesson.provider);
	if (key === null) return null;
	return {
		judge: judgeModel(lesson.provider, key),
		embed: embedModel(lesson.provider, key),
		meter,
	};
}

async function helpersOn(ctx: Ctx, userId: string): Promise<boolean> {
	const profile: { helpers: boolean } = await ctx.runQuery(
		internal.profile.ofUser,
		{ userId },
	);
	return profile.helpers;
}

/** A vector scaled to length 1, as bytes, so a dot product is the cosine. */
function unitBytes(vector: number[]): ArrayBuffer {
	const a = Float32Array.from(vector);
	const norm = Math.hypot(...a) || 1;
	for (let i = 0; i < a.length; i++) a[i] = (a[i] ?? 0) / norm;
	return a.buffer;
}

function dot(a: Float32Array, b: Float32Array): number {
	let sum = 0;
	for (let i = 0; i < Math.min(a.length, b.length); i++) {
		sum += (a[i] ?? 0) * (b[i] ?? 0);
	}
	return sum;
}

const perList = 20;
const embedBatch = 100;

/**
 * Exact meaning search: every note of the learner against the query. Notes without an
 * embedding from this model are embedded first, a batch at a time.
 */
async function byMeaning(
	ctx: Ctx,
	userId: string,
	query: string,
	embed: Embedder,
	meter: Meter,
): Promise<Found[]> {
	const notes: Stored[] = await ctx.runQuery(internal.notes.forMeaning, {
		userId,
	});
	if (!notes.length) return [];
	const stale = notes
		.filter((n) => !n.embedding || n.embedModel !== embed.id)
		.slice(0, embedBatch);
	const { embeddings, usage } = await embedMany({
		model: embed.model,
		values: [query, ...stale.map((n) => n.text)],
	});
	await meter("embed", embed.id, { inputTokens: usage.tokens });
	const vectors = new Map<string, Float32Array>();
	await Promise.all(
		stale.map(async (n, i) => {
			const bytes = unitBytes(embeddings[i + 1] ?? []);
			vectors.set(n._id, new Float32Array(bytes));
			await ctx.runMutation(internal.notes.setEmbedding, {
				id: n._id,
				text: n.text,
				embedding: bytes,
				embedModel: embed.id,
			});
		}),
	);
	for (const n of notes) {
		if (!vectors.has(n._id) && n.embedding && n.embedModel === embed.id) {
			vectors.set(n._id, new Float32Array(n.embedding));
		}
	}
	const q = new Float32Array(unitBytes(embeddings[0] ?? []));
	return notes
		.flatMap((n) => {
			const vec = vectors.get(n._id);
			return vec ? [{ note: n, score: dot(q, vec) }] : [];
		})
		.filter((s) => s.score > 0)
		.sort((a, b) => b.score - a.score)
		.slice(0, perList)
		.map(({ note: { _id, key, text } }) => ({ _id, key, text }));
}

/**
 * Word and meaning search fused by rank (reciprocal rank fusion): a note high in either list
 * ranks high. Without helpers, word search only.
 */
export async function searchNotes(
	ctx: Ctx,
	userId: string,
	query: string,
	helpers: Helpers | null,
	limit: number,
	skip: ReadonlySet<string> = new Set(),
): Promise<Found[]> {
	const lists: Found[][] = [
		await ctx.runQuery(internal.notes.byWords, {
			userId,
			query,
			limit: perList,
		}),
	];
	if (helpers?.embed) {
		lists.push(
			await byMeaning(ctx, userId, query, helpers.embed, helpers.meter),
		);
	}
	const scores = new Map<string, { note: Found; score: number }>();
	for (const list of lists) {
		list.forEach((note, rank) => {
			const s = scores.get(note._id) ?? { note, score: 0 };
			s.score += 1 / (60 + rank);
			scores.set(note._id, s);
		});
	}
	return [...scores.values()]
		.filter((s) => !skip.has(s.note._id))
		.sort((a, b) => b.score - a.score)
		.slice(0, limit)
		.map((s) => s.note);
}

const maxKept = 3;
const maxCandidates = 8;

async function judge(
	{ judge: model, meter }: Helpers,
	message: string,
	before: string,
	candidates: Found[],
): Promise<Found[]> {
	const { output, usage, providerMetadata, response } = await generateText({
		model,
		output: Output.object({
			schema: z.object({ keep: z.array(z.number().int()) }),
		}),
		prompt: [
			"A tutor is about to answer a learner. Pick the notes about this learner that would change or sharpen the tutor's next reply. Keep at most 3; keep none if none fit. Answer with their numbers.",
			before && `The conversation just before:\n${before}`,
			`The learner's message:\n${message}`,
			`Notes:\n${candidates.map((c, i) => `${i + 1}. ${c.key}: ${c.text}`).join("\n")}`,
		]
			.filter(Boolean)
			.join("\n\n"),
	});
	await meter("judge", response.modelId, usage, providerMetadata);
	return [...new Set(output.keep)]
		.filter((i) => i >= 1 && i <= candidates.length)
		.slice(0, maxKept)
		.map((i) => candidates[i - 1] as Found);
}

const notesBlock = (notes: Found[]) =>
	[
		"<recalled_notes>",
		"Notes you kept about this learner that may matter for the message above. Use them where they fit; never read them out.",
		...notes.map((n) => `- ${n.key}: ${n.text}`),
		"</recalled_notes>",
	].join("\n");

const textOf = (m: ModelMessage): string =>
	typeof m.content === "string"
		? m.content
		: m.content
				.map((p) => (p.type === "text" ? p.text : ""))
				.filter(Boolean)
				.join(" ");

function withNotes(m: ModelMessage, text: string): ModelMessage {
	if (m.role !== "user") return m;
	const parts =
		typeof m.content === "string"
			? [{ type: "text" as const, text: m.content }]
			: m.content;
	return { ...m, content: [...parts, { type: "text", text }] };
}

/**
 * The app's hidden note a lesson or home visit opened on, or null for one the learner opened.
 * `material` tells whether it holds the text the lesson studies (see materials.study).
 */
export const openingOf = internalQuery({
	args: { threadId: v.string() },
	returns: v.union(
		v.object({ text: v.string(), material: v.boolean() }),
		v.null(),
	),
	handler: async (ctx, { threadId }) => {
		const lesson = await ctx.db
			.query("lessons")
			.withIndex("by_thread", (q) => q.eq("threadId", threadId))
			.unique();
		const opened =
			lesson ??
			(await ctx.db
				.query("homeVisits")
				.withIndex("by_thread", (q) => q.eq("threadId", threadId))
				.unique());
		if (!opened?.openingMessageId) return null;
		const [note] = await ctx.runQuery(
			components.agent.messages.getMessagesByIds,
			{ messageIds: [opened.openingMessageId], threadId },
		);
		return note?.message
			? {
					text: textOf(note.message as ModelMessage),
					material: Boolean(lesson?.launch),
				}
			: null;
	},
});

/** A material's opening note, sent again once the lesson has outgrown the messages it began with. */
const reopened = (note: string): ModelMessage => ({
	role: "user",
	content: [
		{ type: "text", text: note },
		{
			type: "text",
			text: "(Note from the app: that is how this lesson opened. It has gone on since, and its first messages are left out here. Carry on from the messages below.)",
		},
	],
});

const record = v.object({
	turn: v.string(),
	kept: v.array(v.id("notes")),
	text: v.string(),
});

export const recordsFor = internalQuery({
	args: { threadId: v.string(), turns: v.array(v.string()) },
	returns: v.array(record),
	handler: async (ctx, args) => {
		const rows = await Promise.all(
			args.turns.map((turn) =>
				ctx.db
					.query("recalls")
					.withIndex("by_thread_turn", (q) =>
						q.eq("threadId", args.threadId).eq("turn", turn),
					)
					.unique(),
			),
		);
		return rows.flatMap((r) =>
			r ? [{ turn: r.turn, kept: r.kept, text: r.text }] : [],
		);
	},
});

/** Saves a turn's recall once: a retried turn keeps what the first attempt saved. */
export const keep = internalMutation({
	args: {
		threadId: v.string(),
		turn: v.string(),
		candidates: v.array(v.id("notes")),
		kept: v.array(v.id("notes")),
		text: v.string(),
	},
	returns: record,
	handler: async (ctx, args) => {
		const old = await ctx.db
			.query("recalls")
			.withIndex("by_thread_turn", (q) =>
				q.eq("threadId", args.threadId).eq("turn", args.turn),
			)
			.unique();
		if (old) return { turn: old.turn, kept: old.kept, text: old.text };
		await ctx.db.insert("recalls", args);
		return { turn: args.turn, kept: args.kept, text: args.text };
	},
});

async function recallTurn(
	ctx: Ctx,
	threadId: string,
	turn: string,
	message: ModelMessage,
	before: ModelMessage[],
	shown: ReadonlySet<string>,
): Promise<Recalled | undefined> {
	const lesson: Conversation | null = await ctx.runQuery(
		internal.conversations.byThread,
		{ threadId },
	);
	if (!lesson) return undefined;
	const helpers = await helpersFor(ctx, lesson);
	if (!helpers) return undefined;
	const text = textOf(message);
	// The learner waits for every call made here. A search among notes that are all candidates
	// adds nothing, and neither does a choice among notes that all fit.
	const all: Stored[] = await ctx.runQuery(internal.notes.forMeaning, {
		userId: lesson.userId,
	});
	const left = all
		.filter((note) => !shown.has(note._id))
		.map(({ _id, key, text }) => ({ _id, key, text }));
	const candidates =
		left.length <= maxCandidates
			? left
			: await searchNotes(
					ctx,
					lesson.userId,
					text,
					helpers,
					maxCandidates,
					shown,
				);
	const kept =
		candidates.length <= maxKept
			? candidates
			: await judge(
					helpers,
					text,
					before
						.slice(-4)
						.map((m) => `${m.role}: ${textOf(m)}`)
						.join("\n")
						.slice(-1500),
					candidates,
				);
	return ctx.runMutation(internal.recall.keep, {
		threadId,
		turn,
		candidates: candidates.map((c) => c._id),
		kept: kept.map((k) => k._id),
		text: kept.length ? notesBlock(kept) : "",
	});
}

/** The learner's new message as they said it. Without the recording their words still count. */
async function heardIn(
	ctx: Pick<ActionCtx, "runQuery" | "storage">,
	threadId: string,
	message: ModelMessage,
): Promise<ModelMessage> {
	try {
		const conversation: Conversation | null = await ctx.runQuery(
			internal.conversations.byThread,
			{ threadId },
		);
		return conversation ? await withVoice(ctx, conversation, message) : message;
	} catch (error) {
		console.error("Could not play the recording to the tutor", error);
		return message;
	}
}

/**
 * The tutor's context handler: recalls notes for the new message and places every turn's
 * notes after its message. A recall that fails leaves the turn without notes; the reply goes
 * on. A lesson on a material keeps the note that holds it, once, however long it gets.
 */
export const tutorContext: ContextHandler = async (ctx, args) => {
	const { allMessages, inputPrompt, threadId } = args;
	if (!threadId) return allMessages;
	const turns = [
		...new Set(allMessages.map(turnOf).filter((t) => t !== undefined)),
	];
	const saved: Recalled[] = await ctx.runQuery(internal.recall.recordsFor, {
		threadId,
		turns,
	});
	const records = new Map(saved.map((r) => [r.turn, r]));
	const opening: { text: string; material: boolean } | null =
		await ctx.runQuery(internal.recall.openingOf, { threadId });
	const isOpening = (m: ModelMessage) =>
		opening !== null && m.role === "user" && textOf(m) === opening.text;
	const prompt = inputPrompt.at(-1);
	const turn = turnOf(prompt);
	if (prompt && turn && !records.has(turn)) {
		const shown = new Set([...records.values()].flatMap((r) => r.kept));
		try {
			const made = await recallTurn(
				ctx,
				threadId,
				turn,
				prompt,
				// The judge reads what was said; the app's note is not the learner speaking.
				allMessages
					.slice(0, allMessages.indexOf(prompt))
					.filter((m) => !isOpening(m)),
				shown,
			);
			if (made) records.set(turn, made);
		} catch (error) {
			console.error("Could not recall notes", error);
		}
	}
	const spoken = prompt && (await heardIn(ctx, threadId, prompt));
	const placed = allMessages.map((m) => {
		const text = records.get(turnOf(m) ?? "")?.text;
		const said = spoken && m === prompt ? spoken : m;
		return text ? withNotes(said, text) : said;
	});
	const inView = await withPagesInView(ctx, placed);
	return opening?.material && !allMessages.some(isOpening)
		? [reopened(opening.text), ...inView]
		: inView;
};
