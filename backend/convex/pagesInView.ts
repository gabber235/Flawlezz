// Which drawn pages of documents the tutor still sees in later turns.

import type { ModelMessage } from "ai";
import { internal } from "./_generated/api.js";
import type { ActionCtx } from "./_generated/server.js";

/** How many drawn pages stay in view in later turns. Each costs as much as a page of text. */
const mostKept = 4;

/** The document a drawn page is of, as look_at_pages marks it (convex/documentTools.ts). */
const documentOf = (part: { providerOptions?: unknown }) =>
	(part.providerOptions as { flawlezz?: { document?: string } } | undefined)
		?.flawlezz?.document;

/**
 * Leaves out pages the tutor looked at long ago, and those of a document that was removed: a
 * provider refuses the whole turn over one picture it cannot fetch. The tutor can look again.
 */
export async function withPagesInView(
	ctx: Pick<ActionCtx, "runQuery">,
	messages: ModelMessage[],
): Promise<ModelMessage[]> {
	const ids = new Set<string>();
	for (const message of messages) {
		if (message.role !== "tool") continue;
		for (const part of message.content) {
			if (part.type !== "tool-result" || part.output.type !== "content") {
				continue;
			}
			for (const item of part.output.value) {
				const id = item.type === "file" ? documentOf(item) : undefined;
				if (id) ids.add(id);
			}
		}
	}
	if (!ids.size) return messages;
	const present: ReadonlySet<string> = new Set(
		await ctx.runQuery(internal.documents.present, { ids: [...ids] }),
	);
	let left = mostKept;
	return messages
		.toReversed()
		.map((message) => {
			if (message.role !== "tool") return message;
			const content = message.content.toReversed().map((part) => {
				if (part.type !== "tool-result" || part.output.type !== "content") {
					return part;
				}
				const value = part.output.value
					.toReversed()
					.map((item) => {
						const id = item.type === "file" ? documentOf(item) : undefined;
						if (!id || (present.has(id) && left-- > 0)) return item;
						return {
							type: "text" as const,
							text: "(You saw this page earlier. Look again if you need it.)",
						};
					})
					.toReversed();
				return { ...part, output: { ...part.output, value } };
			});
			return { ...message, content: content.toReversed() };
		})
		.toReversed();
}
