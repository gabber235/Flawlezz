// Study materials: what a learner keeps in their Library to learn from. A text is one they pasted.
// A document is a whole file: the app reads the text of its pages, and a PDF is kept as well, so
// the tutor can look at a page. "Study this" starts a lesson the tutor opens on one of them.

import { ConvexError, v } from "convex/values";
import { internal } from "./_generated/api.js";
import type { Doc, Id } from "./_generated/dataModel.js";
import {
	action,
	internalMutation,
	type MutationCtx,
	mutation,
	type QueryCtx,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { payerFor } from "./conversations.ts";
import { createLesson } from "./lessons.ts";
import {
	materialOpening,
	ownMaterial,
	pagesOf,
	shownOf,
	textOf,
} from "./references.ts";
import { provider, unit } from "./schema.ts";

/**
 * What a Library holds, counted in Unicode code points. A lesson sends a whole text to the model
 * on every turn, so `textChars` also bounds what a turn costs: about 10,000 tokens of English. A
 * document has limits of its own. The totals are checked only when a material is added, so
 * lowering one never takes anything away.
 */
export const limits = {
	titleChars: 120,
	textChars: 40_000,
	count: 300,
	totalChars: 30_000_000,
};

export const documentLimits = {
	pages: 3000,
	// What one mutation can take in, with room to spare. A thick textbook is about 2 MB.
	textBytes: 8 * 1024 * 1024,
	// A page is one row, which holds less than 1 MiB. No page to read comes near this.
	pageChars: 200_000,
	fileBytes: 100 * 1024 * 1024,
};

const length = (text: string) => Array.from(text).length;

/** Extracted text with plain line ends and without the control characters PDFs leave behind. */
const cleaned = (text: string) =>
	text
		.replace(/\r\n?|\f/g, "\n")
		.replace(/(?![\n\t])\p{Cc}/gu, "")
		.trim();

function materialTitle(title: string): string {
	const t = cleaned(title).replace(/\s+/g, " ");
	if (!t || length(t) > limits.titleChars) {
		throw new ConvexError(`A title is 1 to ${limits.titleChars} characters`);
	}
	return t;
}

function materialText(text: string): string {
	const t = cleaned(text);
	if (!t || length(t) > limits.textChars) {
		throw new ConvexError(`A text is 1 to ${limits.textChars} characters`);
	}
	return t;
}

const keyPattern = /^[A-Za-z0-9_-]{8,64}$/;

/** Refuses a key the app made for one press, a "save" or a "launch", in another shape. */
function checkKey(kind: "save" | "launch", key: string): void {
	if (!keyPattern.test(key)) {
		throw new ConvexError(
			`A ${kind} key is 8 to 64 letters, digits, dashes or underscores`,
		);
	}
}

const summary = v.object({
	id: v.id("materials"),
	title: v.string(),
	chars: v.number(),
	createdAt: v.number(),
	unit: v.optional(unit),
	pages: v.optional(v.number()),
});
type Summary = typeof summary.type;

const summaryOf = (m: Doc<"materials">): Summary => ({
	id: m._id,
	title: m.title,
	chars: m.chars,
	createdAt: m._creationTime,
	...(m.pages ? { unit: m.unit, pages: m.pages } : {}),
});

const ofLearner = (ctx: QueryCtx, userId: string) =>
	ctx.db
		.query("materials")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.order("desc")
		// Bounded by limits.count, which create enforces.
		.collect();

/** Refuses `chars` more when the Library has no room for them. */
function checkRoom(kept: Doc<"materials">[], chars: number): void {
	const total = kept.reduce((sum, m) => sum + m.chars, chars);
	if (kept.length >= limits.count || total > limits.totalChars) {
		throw new ConvexError("Your Library is full: remove a material first");
	}
}

/**
 * Saves a text in the learner's Library and returns its row as in list. Refused, never cut, when
 * it is over a limit. The app makes a new `saveKey` (a random id) for each material and sends the
 * same one on every retry: the same key with the same title and text returns the material already
 * saved, also in a Library that is full since. Removing the material frees its key.
 */
export const create = mutation({
	args: { saveKey: v.string(), title: v.string(), text: v.string() },
	returns: summary,
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const { saveKey } = args;
		checkKey("save", saveKey);
		const title = materialTitle(args.title);
		const text = materialText(args.text);
		const saved = await ctx.db
			.query("materials")
			.withIndex("by_user_save", (q) =>
				q.eq("userId", userId).eq("saveKey", saveKey),
			)
			.unique();
		if (saved) {
			const old = saved.pages ? null : await textOf(ctx.db, saved._id);
			if (saved.title !== title || old?.text !== text) {
				throw new ConvexError("That save key was used for another material");
			}
			return summaryOf(saved);
		}
		const chars = length(text);
		checkRoom(await ofLearner(ctx, userId), chars);
		const id = await ctx.db.insert("materials", {
			userId,
			saveKey,
			title,
			chars,
		});
		await ctx.db.insert("materialTexts", { materialId: id, text });
		const added = await ctx.db.get("materials", id);
		if (!added) throw new Error(`Material ${id} was not saved`);
		return summaryOf(added);
	},
});

/** Where the app posts a PDF, for addDocument to name. It works once, within an hour. */
export const uploadUrl = mutation({
	args: {},
	returns: v.string(),
	handler: async (ctx) => {
		await signedIn(ctx);
		return await ctx.storage.generateUploadUrl();
	},
});

const documentArgs = {
	saveKey: v.string(),
	title: v.string(),
	unit,
	/** The text of every page in order, empty where a page has none. */
	pages: v.array(v.string()),
	/** The original PDF. */
	file: v.optional(v.id("_storage")),
};

/**
 * Keeps a whole document and returns its row as in list. Nothing reads it yet: the tutor decides
 * what to read. `saveKey` is as in create. The same PDF under the same name is kept once, and a
 * refused one is deleted.
 */
export const addDocument = action({
	args: documentArgs,
	returns: summary,
	handler: async (ctx, args): Promise<Summary> => {
		const userId = await signedIn(ctx);
		try {
			return await ctx.runMutation(internal.materials.keepDocument, {
				...args,
				userId,
			});
		} catch (error) {
			// Only a refusal is sure to have kept nothing.
			if (args.file && error instanceof ConvexError) {
				await ctx.storage.delete(args.file);
			}
			throw error;
		}
	},
});

/** A file's name as a title: cut, never refused, since the learner did not type it. */
const documentTitle = (name: string) =>
	materialTitle(
		Array.from(cleaned(name)).slice(0, limits.titleChars).join("") ||
			"Document",
	);

/** The cleaned pages of a document and its stored file, or a refusal when it cannot be kept. */
async function checkedDocument(
	ctx: MutationCtx,
	texts: string[],
	file?: Id<"_storage">,
) {
	const pages = texts.map((page) =>
		cleaned(page).slice(0, documentLimits.pageChars),
	);
	const blank = pages.filter((page) => !page).length;
	if (!pages.length || (blank === pages.length && !file)) {
		throw new ConvexError("This document has nothing to read");
	}
	const stored = file && (await ctx.db.system.get("_storage", file));
	if (file && !stored) throw new ConvexError("Upload this document again");
	const size = new TextEncoder().encode(pages.join("")).byteLength;
	if (
		pages.length > documentLimits.pages ||
		size > documentLimits.textBytes ||
		(stored && stored.size > documentLimits.fileBytes)
	) {
		throw new ConvexError("This document is too long");
	}
	return { pages, blank, stored };
}

/** The first of these documents whose original is this very file. */
async function samePdf(
	ctx: MutationCtx,
	materials: Doc<"materials">[],
	sha256: string,
): Promise<Doc<"materials"> | undefined> {
	for (const m of materials) {
		const other = m.file && (await ctx.db.system.get("_storage", m.file));
		if (other && other.sha256 === sha256) return m;
	}
	return undefined;
}

export const keepDocument = internalMutation({
	args: { ...documentArgs, userId: v.string() },
	returns: summary,
	handler: async (ctx, { userId, saveKey, unit, file, ...args }) => {
		checkKey("save", saveKey);
		const title = documentTitle(args.title);
		const { pages, blank, stored } = await checkedDocument(
			ctx,
			args.pages,
			file,
		);
		const chars = pages.reduce((sum, page) => sum + length(page), 0);

		const kept = await ofLearner(ctx, userId);
		const same =
			kept.find((m) => m.saveKey === saveKey) ??
			(stored &&
				(await samePdf(
					ctx,
					kept.filter((m) => m.title === title && m.chars === chars),
					stored.sha256,
				)));
		if (same) {
			if (file && file !== same.file) await ctx.storage.delete(file);
			return summaryOf(same);
		}
		checkRoom(kept, chars);

		const id = await ctx.db.insert("materials", {
			userId,
			saveKey,
			title,
			chars,
			unit,
			pages: pages.length,
			...(blank ? { blank } : {}),
			...(file ? { file } : {}),
		});
		for (const [i, text] of pages.entries()) {
			await ctx.db.insert("materialPages", {
				materialId: id,
				userId,
				number: i + 1,
				text,
			});
		}
		const added = await ctx.db.get("materials", id);
		if (!added) throw new Error(`Material ${id} was not saved`);
		return summaryOf(added);
	},
});

/** The learner's materials, newest first and without their texts, and the Library's limits. */
export const list = query({
	args: {},
	returns: v.object({
		materials: v.array(summary),
		limits: v.object({
			titleChars: v.number(),
			textChars: v.number(),
			count: v.number(),
			totalChars: v.number(),
		}),
	}),
	handler: async (ctx) => {
		const userId = await signedIn(ctx);
		return {
			materials: (await ofLearner(ctx, userId)).map(summaryOf),
			limits,
		};
	},
});

// How much of a document the Library shows. Nobody reads a book there.
const readable = 100_000;

/**
 * One of the learner's materials with its text, or null when it is not in their Library. Of a
 * long document it is only the beginning.
 */
export const get = query({
	args: { id: v.id("materials") },
	returns: v.union(v.object({ ...summary.fields, text: v.string() }), v.null()),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const material = await ownMaterial(ctx.db, userId, args.id);
		if (!material) return null;
		if (!material.pages) {
			const { text } = await textOf(ctx.db, material._id);
			return { ...summaryOf(material), text };
		}
		const name = { page: "Page", slide: "Slide", part: "Part" }[
			material.unit ?? "page"
		];
		const shown: string[] = [];
		let size = 0;
		for await (const page of pagesOf(ctx.db, material._id)) {
			if (size >= readable) break;
			size += page.text.length;
			if (page.text) shown.push(`## ${name} ${page.number}\n\n${page.text}`);
		}
		return { ...summaryOf(material), text: shown.join("\n\n") };
	},
});

/**
 * Deletes a material from the Library: at once for the learner, and then a document's pages and
 * file in steps. Doing it again does nothing. Lessons already started on it go on with what the
 * tutor read: that stays in their threads, and in logged model calls (convex/logs.ts).
 */
export const remove = mutation({
	args: { id: v.id("materials") },
	returns: v.null(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const material = await ownMaterial(ctx.db, userId, args.id);
		if (!material) return null;
		if (material.pages) {
			if (material.file) await ctx.storage.delete(material.file);
			await ctx.scheduler.runAfter(0, internal.materials.clear, {
				materialId: material._id,
			});
		} else {
			const { _id: textId } = await textOf(ctx.db, material._id);
			await ctx.db.delete("materialTexts", textId);
		}
		await ctx.db.delete("materials", material._id);
		return null;
	},
});

const batch = 200;

/** Deletes the pages of a removed document, what was drawn of them, and its index. */
export const clear = internalMutation({
	args: { materialId: v.id("materials") },
	returns: v.null(),
	handler: async (ctx, { materialId }) => {
		const pages = await pagesOf(ctx.db, materialId).take(batch);
		for (const page of pages) {
			if (page.picture) await ctx.storage.delete(page.picture);
			await ctx.db.delete("materialPages", page._id);
		}
		const sections = await ctx.db
			.query("materialSections")
			.withIndex("by_material", (q) => q.eq("materialId", materialId))
			.take(batch);
		for (const { _id } of sections) {
			await ctx.db.delete("materialSections", _id);
		}
		if (pages.length === batch || sections.length === batch) {
			await ctx.scheduler.runAfter(0, internal.materials.clear, { materialId });
		}
		return null;
	},
});

/**
 * "Study this": starts a lesson on a material. The tutor opens it, or answers `ask` when the
 * learner said what they want from it: their first message. `provider` picks who pays, as in
 * lessons.start. The app makes a new `launchKey` (a random id) for each deliberate press and
 * sends the same one on every retry: the same key returns the same lesson, still on its first
 * payer, with no second message, reply or charge, also after that payer or the material is gone.
 */
export const study = mutation({
	args: {
		id: v.id("materials"),
		launchKey: v.string(),
		provider: v.union(provider, v.literal("trial")),
		ask: v.optional(v.string()),
	},
	returns: v.object({ threadId: v.string() }),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		checkKey("launch", args.launchKey);
		const started = await ctx.db
			.query("lessons")
			.withIndex("by_user_launch", (q) =>
				q.eq("userId", userId).eq("launch.key", args.launchKey),
			)
			.unique();
		if (started) {
			if (started.launch?.materialId !== args.id) {
				throw new ConvexError("That launch key was used for another material");
			}
			return { threadId: started.threadId };
		}
		const material = await ownMaterial(ctx.db, userId, args.id);
		if (!material) {
			throw new ConvexError("This material is not in your Library");
		}
		const payer = await payerFor(ctx.db, userId, args.provider);
		const ask = args.ask?.trim();
		const threadId = await createLesson(ctx, userId, payer, {
			note: materialOpening(
				await shownOf(ctx.db, material),
				crypto.randomUUID(),
				Boolean(ask),
			),
			...(ask ? { ask } : {}),
			title: material.title,
			launch: { key: args.launchKey, materialId: material._id },
		});
		return { threadId };
	},
});
