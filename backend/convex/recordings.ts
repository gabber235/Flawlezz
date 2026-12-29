// The learner's own voice for the tutor. The app uploads what the learner said just before it
// sends the answer; the tutor hears it in that turn only, when its model can. The words the app
// wrote down are what stays. A recording is deleted shortly after its upload, whatever happens.

import type { ModelMessage } from "ai";
import { v } from "convex/values";
import { internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import {
	type ActionCtx,
	internalMutation,
	internalQuery,
	type MutationCtx,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import type { Conversation } from "./conversations.ts";
import { hears, tutorModelId } from "./models.ts";
import { refuse } from "./pages.ts";

export const recordingLimits = {
	// Over a quarter of an hour as browsers and Macs compress speech. The model takes 20 minutes.
	bytes: 5 * 1024 * 1024,
	/** How many a learner may have waiting, and how many can go with one answer. */
	unsent: 10,
	// Long enough for a slow reply and the Agent's own retries.
	lifetime: 15 * 60 * 1000,
};

/**
 * What the bytes really are, whatever the request calls them, or null for anything else. These
 * are the kinds every model that hears takes.
 */
export function recordingType(bytes: Uint8Array): string | null {
	const at = (start: number, word: string) =>
		[...word].every((c, i) => bytes[start + i] === c.charCodeAt(0));
	if (at(0, "RIFF") && at(8, "WAVE")) return "audio/wav";
	if (at(4, "ftyp")) return "audio/mp4";
	if (at(0, "OggS")) return "audio/ogg";
	return null;
}

/**
 * POST /recordings with the sound as the body and the app's Convex token: keeps it for the
 * signed in learner for a few minutes and answers `{ recording }`, the id to send it with.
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
	if (Number(request.headers.get("content-length")) > recordingLimits.bytes) {
		return refuse(413, "This recording is too large");
	}
	const bytes = new Uint8Array(await request.arrayBuffer());
	if (bytes.byteLength > recordingLimits.bytes) {
		return refuse(413, "This recording is too large");
	}
	const type = recordingType(bytes);
	if (!type) return refuse(415, "This is not a recording");
	const file = await ctx.storage.store(new Blob([bytes], { type }));
	let recording: Id<"recordings"> | null;
	try {
		recording = await ctx.runMutation(internal.recordings.add, {
			userId,
			file,
			type,
		});
	} catch (error) {
		// Nothing else would ever delete it.
		await ctx.storage.delete(file);
		throw error;
	}
	return recording
		? Response.json({ recording })
		: refuse(429, "Too many recordings were uploaded");
}

/** Records an upload and plans its end, or deletes it and returns null when too many wait. */
export const add = internalMutation({
	args: { userId: v.string(), file: v.id("_storage"), type: v.string() },
	returns: v.union(v.id("recordings"), v.null()),
	handler: async (ctx, args) => {
		const waiting = await ctx.db
			.query("recordings")
			.withIndex("by_user_turn", (q) =>
				q.eq("userId", args.userId).eq("turn", undefined),
			)
			.take(recordingLimits.unsent);
		if (waiting.length >= recordingLimits.unsent) {
			await ctx.storage.delete(args.file);
			return null;
		}
		const id = await ctx.db.insert("recordings", args);
		await ctx.scheduler.runAfter(
			recordingLimits.lifetime,
			internal.recordings.drop,
			{ id },
		);
		return id;
	},
});

/** Deletes a recording for good. */
export const drop = internalMutation({
	args: { id: v.id("recordings") },
	returns: v.null(),
	handler: async (ctx, { id }) => {
		const recording = await ctx.db.get(id);
		if (recording) {
			await ctx.storage.delete(recording.file);
			await ctx.db.delete(id);
		}
		return null;
	},
});

/**
 * Lets the tutor hear `ids` in the turn that `message` starts. One that is gone, was sent before
 * or is someone else's is left out: the words say the same, so an answer never waits for it.
 */
export async function hearIn(
	ctx: MutationCtx,
	userId: string,
	message: ModelMessage,
	ids: Id<"recordings">[] = [],
) {
	const turn = turnOf(message);
	if (!turn) return;
	for (const [place, id] of ids.slice(0, recordingLimits.unsent).entries()) {
		const recording = await ctx.db.get(id);
		if (recording?.userId !== userId || recording.turn) continue;
		await ctx.db.patch(id, { turn, place });
	}
}

export const ofTurn = internalQuery({
	args: { userId: v.string(), turn: v.string() },
	returns: v.array(v.object({ file: v.id("_storage"), type: v.string() })),
	handler: async (ctx, { userId, turn }) => {
		const rows = await ctx.db
			.query("recordings")
			.withIndex("by_user_turn", (q) => q.eq("userId", userId).eq("turn", turn))
			.take(recordingLimits.unsent);
		// As they were said, not as they came in.
		return rows
			.sort((a, b) => (a.place ?? 0) - (b.place ?? 0))
			.map(({ file, type }) => ({ file, type }));
	},
});

/** The tag lessons.send and home.send put on a learner message, naming its turn. */
export const turnOf = (m: ModelMessage | undefined): string | undefined => {
	const turn = (m?.providerOptions?.flawlezz as { turn?: unknown } | undefined)
		?.turn;
	return m?.role === "user" && typeof turn === "string" ? turn : undefined;
};

const heardNote =
	"(Note from the app: the learner said this aloud, and the recording follows. The text above was written down by speech recognition.)";

/** `message` with what the learner sounded like, when the tutor's model can hear it. */
export async function withVoice(
	ctx: Pick<ActionCtx, "runQuery" | "storage">,
	conversation: Conversation,
	message: ModelMessage,
): Promise<ModelMessage> {
	const turn = turnOf(message);
	if (message.role !== "user" || !turn) return message;
	if (!hears(tutorModelId(conversation))) return message;
	const recordings: { file: Id<"_storage">; type: string }[] =
		await ctx.runQuery(internal.recordings.ofTurn, {
			userId: conversation.userId,
			turn,
		});
	const parts = (
		await Promise.all(
			recordings.map(async ({ file, type }) => {
				const sound = await ctx.storage.get(file);
				return sound
					? [
							{
								type: "file" as const,
								data: new Uint8Array(await sound.arrayBuffer()),
								mediaType: type,
							},
						]
					: [];
			}),
		)
	).flat();
	if (!parts.length) return message;
	const said =
		typeof message.content === "string"
			? [{ type: "text" as const, text: message.content }]
			: message.content;
	return {
		...message,
		content: [...said, { type: "text", text: heardNote }, ...parts],
	};
}
