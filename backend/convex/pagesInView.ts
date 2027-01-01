// Which drawn pages of documents the tutor still sees in later turns.

import type { ModelMessage } from "ai";
import { internal } from "./_generated/api.js";
import type { ActionCtx } from "./_generated/server.js";

/** How many drawn pages stay in view in later turns. Each costs as much as a page of text. */
const mostKept = 4;

type ToolMessage = Extract<ModelMessage, { role: "tool" }>;
type ToolOutput = Extract<
	ToolMessage["content"][number],
	{ type: "tool-result" }
>["output"];
type Item = Extract<ToolOutput, { type: "content" }>["value"][number];

/** The document a drawn page is of, as look_at_pages marks it (convex/documentTools.ts). */
const documentOf = (item: Item) =>
	item.type === "file"
		? (item.providerOptions as { flawlezz?: { document?: string } } | undefined)
				?.flawlezz?.document
		: undefined;

/** Everything the tools of a message gave back, piece by piece. */
const itemsOf = (message: ModelMessage): Item[] =>
	message.role === "tool"
		? message.content.flatMap((part) =>
				part.type === "tool-result" && part.output.type === "content"
					? part.output.value
					: [],
			)
		: [];

/** The message with each of those pieces changed, the last one first. */
function withItems(
	message: ModelMessage,
	change: (item: Item) => Item,
): ModelMessage {
	if (message.role !== "tool") return message;
	const content = message.content.toReversed().map((part) => {
		if (part.type !== "tool-result" || part.output.type !== "content") {
			return part;
		}
		const value = part.output.value.toReversed().map(change).toReversed();
		return { ...part, output: { ...part.output, value } };
	});
	return { ...message, content: content.toReversed() };
}

/**
 * Leaves out pages the tutor looked at long ago, and those of a document that was removed: a
 * provider refuses the whole turn over one picture it cannot fetch. The tutor can look again.
 */
export async function withPagesInView(
	ctx: Pick<ActionCtx, "runQuery">,
	messages: ModelMessage[],
): Promise<ModelMessage[]> {
	const ids = new Set(
		messages.flatMap(itemsOf).flatMap((item) => documentOf(item) ?? []),
	);
	if (!ids.size) return messages;
	const present: ReadonlySet<string> = new Set(
		await ctx.runQuery(internal.documents.present, { ids: [...ids] }),
	);
	let left = mostKept;
	const inView = (item: Item): Item => {
		const id = documentOf(item);
		if (!id || (present.has(id) && left-- > 0)) return item;
		return {
			type: "text",
			text: "(You saw this page earlier. Look again if you need it.)",
		};
	};
	return messages
		.toReversed()
		.map((message) => withItems(message, inView))
		.toReversed();
}
