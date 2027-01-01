// What a learner can put in one message, in a lesson or the home chat: words, pictures, and texts
// and documents from their Library. Each text or document goes in as a note from the app just
// before the message.

import type { ModelMessage } from "ai";
import { ConvexError, v } from "convex/values";
import type { Doc, Id } from "./_generated/dataModel.js";
import type { MutationCtx } from "./_generated/server.js";
import { sayOnce } from "./pictures.ts";
import { materialAdded, ownMaterial, shownOf } from "./references.ts";

/** The arguments of a message. Apps before 0.6 send one `picture` and one `material`. */
export const said = {
	text: v.string(),
	pictures: v.optional(v.array(v.id("pictures"))),
	materials: v.optional(v.array(v.id("materials"))),
	recordings: v.optional(v.array(v.id("recordings"))),
	picture: v.optional(v.id("pictures")),
	material: v.optional(v.id("materials")),
};
type Said = {
	text: string;
	pictures?: Id<"pictures">[];
	materials?: Id<"materials">[];
	recordings?: Id<"recordings">[];
	picture?: Id<"pictures">;
	material?: Id<"materials">;
};
type Added = NonNullable<Doc<"lessons">["added"]>;

const most = {
	/**
	 * How many Library texts a conversation holds, the one a lesson was started on included. The
	 * whole text goes to the model on every later turn. Documents do not count: only their
	 * beginning goes along.
	 */
	texts: 3,
	/** How many texts and documents go with one message. */
	message: 10,
};

/** The pictures and the texts and documents of a message, whichever app sent it. */
function brought(args: Said) {
	const pictures = args.pictures ?? (args.picture ? [args.picture] : []);
	const materials = args.materials ?? (args.material ? [args.material] : []);
	const ids = [...new Set(materials)];
	if (ids.length > most.message) {
		throw new ConvexError("These are too many documents for one message");
	}
	return { pictures, ids };
}

/** Refuses a text that the conversation has no room for. */
function checkTexts(
	{ added = [], launch }: { added?: Added; launch?: unknown },
	materials: { document?: Id<"materials"> }[],
) {
	const isText = (a: { document?: Id<"materials"> }) => !a.document;
	const held = added.filter(isText).length + (launch ? 1 : 0);
	const more = materials.filter(isText).length;
	if (more && held + more > most.texts) {
		throw new ConvexError("This lesson already has three texts");
	}
}

/**
 * Saves a message through `save`, whose second argument says whether the tutor answers it.
 * Returns the learner's message and everything added to the conversation so far.
 */
export async function say(
	ctx: MutationCtx,
	conversation: {
		userId: string;
		threadId: string;
		added?: Added;
		launch?: unknown;
	},
	args: Said,
	save: (
		message: ModelMessage,
		answered: boolean,
	) => Promise<{ messageId: string }>,
): Promise<{ messageId: string; added: Added }> {
	const { pictures, ids } = brought(args);
	const added = [...(conversation.added ?? [])];
	// A note goes in without the tag of a learner's message: recall would search with, embed and
	// judge all of it.
	const withNotes = async (message?: ModelMessage) => {
		const materials = await Promise.all(
			ids.map((id) => addable(ctx, conversation.userId, id)),
		);
		checkTexts(conversation, materials);
		const noteIds: string[] = [];
		for (const [i, { note }] of materials.entries()) {
			const last = i === materials.length - 1;
			const { messageId } = await save(
				{ role: "user", content: note(Boolean(message)) },
				!message && last,
			);
			noteIds.push(messageId);
		}
		const messageId = message
			? (await save(message, true)).messageId
			: (noteIds.at(-1) ?? "");
		for (const [i, { title, document }] of materials.entries()) {
			added.push({
				noteId: noteIds[i] ?? "",
				messageId,
				title,
				...(document ? { document } : {}),
			});
		}
		return { messageId };
	};
	const alone = ids.length && !pictures.length && !args.text.trim();
	const messageId = alone
		? (await withNotes()).messageId
		: await sayOnce(ctx, conversation, { ...args, pictures }, withNotes);
	return { messageId, added };
}

/** The learner's own material, with the note that brings it into a conversation. */
async function addable(ctx: MutationCtx, userId: string, id: Id<"materials">) {
	const material = await ownMaterial(ctx.db, userId, id);
	if (!material) throw new ConvexError("This material is not in your Library");
	const shown = await shownOf(ctx.db, material);
	return {
		title: material.title,
		...(material.pages ? { document: id } : {}),
		note: (asked: boolean) => materialAdded(shown, crypto.randomUUID(), asked),
	};
}
