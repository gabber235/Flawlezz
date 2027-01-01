// Pictures a learner shows the tutor: a photo of their notes, a slide, a drawing. The app
// shrinks a picture before it sends it, uploads it here, and then names it in lessons.send or
// home.send. One that is never sent is deleted within two days.

import { ConvexError, v } from "convex/values";
import { internal } from "./_generated/api.js";
import type { Doc, Id } from "./_generated/dataModel.js";
import {
	type ActionCtx,
	internalMutation,
	type MutationCtx,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { refuse } from "./pages.ts";
import { hearIn } from "./recordings.ts";

export const pictureLimits = {
	// Every provider takes a picture this large, also after base64 made it a third larger.
	bytes: 3 * 1024 * 1024,
	// How many a learner may have uploaded without sending them.
	unsent: 20,
	// How many go with one message.
	message: 10,
};

const day = 24 * 60 * 60 * 1000;
const batch = 50;

/** What the bytes really are, whatever the request calls them, or null for anything else. */
export function pictureType(bytes: Uint8Array): string | null {
	const starts = (...magic: number[]) => magic.every((b, i) => bytes[i] === b);
	if (starts(0xff, 0xd8, 0xff)) return "image/jpeg";
	if (starts(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a))
		return "image/png";
	return null;
}

/**
 * POST /pictures with the JPEG or PNG as the body and the app's Convex token: keeps it for the
 * signed in learner and answers `{ picture, url }`: the id to send it with, and
 * the address its message will show.
 */
export async function upload(
	ctx: ActionCtx,
	request: Request,
): Promise<Response> {
	let userId: string;
	try {
		userId = await signedIn(ctx);
	} catch {
		return refuse(401, "Sign in first");
	}
	if (Number(request.headers.get("content-length")) > pictureLimits.bytes) {
		return refuse(413, "This picture is too large");
	}
	const bytes = new Uint8Array(await request.arrayBuffer());
	if (bytes.byteLength > pictureLimits.bytes) {
		return refuse(413, "This picture is too large");
	}
	const type = pictureType(bytes);
	if (!type) return refuse(415, "This is not a JPEG or PNG picture");
	const file = await ctx.storage.store(new Blob([bytes], { type }));
	const picture: Id<"pictures"> | null = await ctx.runMutation(
		internal.pictures.add,
		{ userId, file, type },
	);
	return picture
		? Response.json({ picture, url: await ctx.storage.getUrl(file) })
		: refuse(429, "Too many pictures were uploaded and not sent");
}

/** Records an upload, or deletes it and returns null when too many wait unsent. */
export const add = internalMutation({
	args: { userId: v.string(), file: v.id("_storage"), type: v.string() },
	returns: v.union(v.id("pictures"), v.null()),
	handler: async (ctx, args) => {
		const waiting = await ctx.db
			.query("pictures")
			.withIndex("by_user_thread", (q) =>
				q.eq("userId", args.userId).eq("threadId", undefined),
			)
			.take(pictureLimits.unsent);
		if (waiting.length >= pictureLimits.unsent) {
			await ctx.storage.delete(args.file);
			return null;
		}
		return await ctx.db.insert("pictures", args);
	},
});

/**
 * Saves what a learner said through `save` and returns the message's id. An upload is sent once:
 * the app sends it again only when it never heard back, so that finds the message there is.
 */
export async function sayOnce(
	ctx: MutationCtx,
	conversation: { userId: string; threadId: string },
	said: {
		text: string;
		pictures?: Id<"pictures">[];
		/** What the learner said aloud of `text`, for the tutor to hear. */
		recordings?: Id<"recordings">[];
	},
	save: (
		message: Awaited<ReturnType<typeof learnerMessage>>,
	) => Promise<{ messageId: string }>,
): Promise<string> {
	const shown = await shownBy(ctx, conversation, said.pictures ?? []);
	const message = await learnerMessage(ctx, said.text, shown);
	const before = shown.find((picture) => picture.messageId)?.messageId;
	if (before) return before;
	const { messageId } = await save(message);
	await hearIn(ctx, conversation.userId, message, said.recordings);
	const { threadId } = conversation;
	for (const { _id } of shown) {
		await ctx.db.patch("pictures", _id, { threadId, messageId });
	}
	return messageId;
}

/** The learner's own pictures `ids`. A picture belongs to one conversation. */
async function shownBy(
	ctx: MutationCtx,
	{ userId, threadId }: { userId: string; threadId: string },
	ids: Id<"pictures">[],
): Promise<Doc<"pictures">[]> {
	if (ids.length > pictureLimits.message) {
		throw new ConvexError("These are too many pictures for one message");
	}
	return await Promise.all(
		ids.map(async (id) => {
			const picture = await ctx.db.get("pictures", id);
			if (
				picture?.userId !== userId ||
				(picture.threadId ?? threadId) !== threadId
			) {
				throw new ConvexError("This picture is gone");
			}
			return picture;
		}),
	);
}

/**
 * What a learner said as the tutor's Agent saves it, with the pictures they showed. The tag names
 * the turn, so recall can place its notes after this message in every later turn
 * (convex/recall.ts); without words there is nothing to recall by. Providers ignore an option
 * they don't know.
 */
async function learnerMessage(
	ctx: MutationCtx,
	said: string,
	pictures: Doc<"pictures">[],
) {
	const text = said.trim();
	const tag = { providerOptions: { flawlezz: { turn: crypto.randomUUID() } } };
	if (!pictures.length) {
		if (!text) throw new ConvexError("Say something first");
		return { role: "user" as const, content: text, ...tag };
	}
	const images = await Promise.all(
		pictures.map(async ({ file, type }) => {
			const url = await ctx.storage.getUrl(file);
			if (!url) throw new ConvexError("This picture is gone");
			return { type: "image" as const, image: url, mediaType: type };
		}),
	);
	return {
		role: "user" as const,
		content: [...(text ? [{ type: "text" as const, text }] : []), ...images],
		...(text ? tag : {}),
	};
}

/** Deletes pictures that were uploaded over a day ago and never sent. Runs every night. */
export const sweep = internalMutation({
	args: {},
	returns: v.null(),
	handler: async (ctx) => {
		const old = await ctx.db
			.query("pictures")
			.withIndex("by_thread", (q) =>
				q.eq("threadId", undefined).lt("_creationTime", Date.now() - day),
			)
			.take(batch);
		for (const picture of old) {
			await ctx.storage.delete(picture.file);
			await ctx.db.delete(picture._id);
		}
		if (old.length === batch) {
			await ctx.scheduler.runAfter(0, internal.pictures.sweep, {});
		}
		return null;
	},
});

/**
 * Deletes every picture of an account. Account deletion calls this; it is internal so no app
 * can call it.
 */
export const forget = internalMutation({
	args: { userId: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const rows = await ctx.db
			.query("pictures")
			.withIndex("by_user_thread", (q) => q.eq("userId", args.userId))
			.take(batch);
		for (const picture of rows) {
			await ctx.storage.delete(picture.file);
			await ctx.db.delete(picture._id);
		}
		if (rows.length === batch) {
			await ctx.scheduler.runAfter(0, internal.pictures.forget, args);
		}
		return null;
	},
});
