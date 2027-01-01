// How the tutor works through the learner's documents. It decides itself what to read and how
// closely: a skim, a search, some pages, a look at one, or an index of all of it. The app never
// asks the learner to pick pages or sort an upload first (docs/product.md, What happens to an
// upload).

import { createTool, type ToolCtx } from "@convex-dev/agent";
import { ConvexError } from "convex/values";
import { z } from "zod";
import { internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import type { Conversation } from "./conversations.ts";
import { helpersFor } from "./recall.ts";

async function conversationOf(ctx: ToolCtx): Promise<Conversation> {
	const found: Conversation | null = ctx.threadId
		? await ctx.runQuery(internal.conversations.byThread, {
				threadId: ctx.threadId,
			})
		: null;
	if (!found) throw new ConvexError("This tool runs inside a conversation");
	return found;
}

const document = z
	.string()
	.describe("The document's id, from a note or list_documents");
const page = z.number().int().min(1);

const listDocuments = createTool({
	description:
		"List the documents and texts in the learner's Library, with their ids. Use it when they mention something they gave you before.",
	inputSchema: z.object({}),
	execute: async (ctx): Promise<string> => {
		const { userId } = await conversationOf(ctx);
		return await ctx.runQuery(internal.documents.list, { userId });
	},
});

const skimDocument = createTool({
	description:
		"Look quickly through a document to see what is where: the first words of each page, or what each part is about if it was indexed.",
	inputSchema: z.object({
		document,
		from: page.optional().describe("The first page, or leave it out"),
		to: page.optional().describe("The last page, or leave it out"),
	}),
	execute: async (ctx, args): Promise<string> => {
		const { userId } = await conversationOf(ctx);
		return await ctx.runQuery(internal.documents.skim, { userId, ...args });
	},
});

const readDocument = createTool({
	description:
		"Read the full text of a range of pages. It stops after about 40,000 characters and says where to go on.",
	inputSchema: z.object({ document, from: page, to: page }),
	execute: async (ctx, args): Promise<string> => {
		const { userId } = await conversationOf(ctx);
		return await ctx.runQuery(internal.documents.read, { userId, ...args });
	},
});

const searchDocuments = createTool({
	description:
		"Find pages that have certain words, in one document or in the whole Library. It matches words, not meanings, so use the document's own terms and language.",
	inputSchema: z.object({
		query: z.string().describe("A few words that would be on the page"),
		document: document
			.optional()
			.describe("Leave it out to search everything in the Library"),
	}),
	execute: async (ctx, args): Promise<string> => {
		const { userId } = await conversationOf(ctx);
		return await ctx.runQuery(internal.documents.search, { userId, ...args });
	},
});

type Seen = {
	materialId: string;
	pages: { number: number; url: string }[];
};

const lookAtPages = createTool({
	description:
		"See pages of a PDF as pictures: a diagram, a formula, a table, handwriting, or a page without text. At most 4 at a time.",
	inputSchema: z.object({ document, pages: z.array(page).min(1).max(4) }),
	execute: async (ctx, { document, pages }): Promise<Seen | string> => {
		const { userId } = await conversationOf(ctx);
		const found: Id<"materials"> | string = await ctx.runQuery(
			internal.documents.lookable,
			{ userId, document },
		);
		if (found !== document) return found;
		try {
			const seen: Seen["pages"] = await ctx.runAction(
				internal.pageDrawing.draw,
				{ materialId: document as Id<"materials">, pages },
			);
			return seen.length
				? { materialId: document, pages: seen }
				: "It has no such pages.";
		} catch (error) {
			console.error("Could not draw pages", error);
			return "These pages could not be drawn. Read their text instead, or say that you cannot see them.";
		}
	},
	toModelOutput: (_ctx, { output }) =>
		typeof output === "string"
			? { type: "text", value: output }
			: {
					type: "content",
					value: output.pages.flatMap(({ number, url }) => [
						{ type: "text" as const, text: `Page ${number}:` },
						{
							type: "file" as const,
							mediaType: "image/jpeg",
							data: { type: "url" as const, url: new URL(url) },
							providerOptions: { flawlezz: { document: output.materialId } },
						},
					]),
				},
});

/**
 * How long the tutor waits for an index before it goes on with what there is. The app gives up on
 * a reply that is silent for 60 seconds.
 */
const patience = { total: 40_000, between: 1000 };

const indexDocument = createTool({
	description:
		"Have all of a long document read once and get an overview of it: what every few pages are about and which ideas they hold. It costs the learner money and can take a minute, so use it when you will work through most of a document, such as for an exam or a plan over several lessons. For a question or a chapter, search and read instead. The overview stays: skim_document shows it from then on.",
	inputSchema: z.object({ document }),
	execute: async (ctx, { document }, { abortSignal }): Promise<string> => {
		const conversation = await conversationOf(ctx);
		const { userId, threadId } = conversation;
		if (!(await helpersFor(ctx, conversation))) {
			return "The learner turned extra model calls off in Memory, so it cannot be indexed. Skim and read it yourself.";
		}
		const materialId: Id<"materials"> | null = await ctx.runMutation(
			internal.documentIndex.begin,
			{ userId, threadId, document },
		);
		if (!materialId) {
			return "Only a document in their Library can be indexed. A pasted text is short enough to read.";
		}
		const until = Date.now() + patience.total;
		let at: { done: number; coming: number; total: number };
		while (true) {
			at = await ctx.runQuery(internal.documentIndex.progress, { materialId });
			if (!at.coming || Date.now() > until || abortSignal?.aborted) break;
			await new Promise((next) => setTimeout(next, patience.between));
		}
		if (!at.done) {
			return at.coming
				? "It is being read and has nothing to show yet. Go on with a skim, and look again later."
				: "It could not be indexed. Skim and read it yourself.";
		}
		const overview: string = await ctx.runQuery(internal.documents.skim, {
			userId,
			document,
		});
		return at.coming
			? `${overview}\nThe rest is still being read. Go on with this, and skim again later.`
			: overview;
	},
});

/** The tools for a learner who has something to read. */
export const documentTools = {
	list_documents: listDocuments,
	skim_document: skimDocument,
	read_document: readDocument,
	search_documents: searchDocuments,
	look_at_pages: lookAtPages,
	index_document: indexDocument,
};
