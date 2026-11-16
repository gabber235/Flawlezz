import type { Conversation } from "@flawlezz/protocol";

const askHeader = /^ *(:{3,})ask\b[^\n{]*\{([^}\n]*)\}[^\n]*$/gm;

const askId = /#([\w-]+)/;
const askKind = /\banswer="?(\w+)"?/;

/**
 * The questions the tutor asked with ask blocks (`:::ask[label]{#name answer=kind}`), and
 * whether the learner answered them. The one reading of ask blocks in the engine; the screen
 * draws them with the same directive syntax.
 */
export interface Ask {
	readonly id: string;
	/** text (a short answer), number, or long (a few sentences). */
	readonly kind: string;
	readonly question: string;
	/** The tutor's message is complete, so the card takes an answer. */
	readonly complete: boolean;
	readonly answered: boolean;
}

/** Every ask block in the conversation, oldest first. */
export function asks(conversation: Conversation): Ask[] {
	const answered = new Set(
		conversation.messages.flatMap((m) =>
			m.parts.flatMap((p) => (p.kind === "answer" ? [p.ask] : [])),
		),
	);
	return conversation.messages.flatMap((message) =>
		message.role === "tutor"
			? message.parts.flatMap((part) => {
					if (part.kind !== "text") {
						return [];
					}
					return [...part.text.matchAll(askHeader)].flatMap((header) => {
						const attributes = header[2] ?? "";
						const id = attributes.match(askId)?.[1];
						if (!id) {
							return [];
						}
						const rest = part.text.slice(header.index + header[0].length + 1);
						const close = rest.match(new RegExp(`^ *${header[1]} *$`, "m"));
						const kind = attributes.match(askKind)?.[1] ?? "text";
						return [
							{
								id,
								kind,
								question: (close ? rest.slice(0, close.index) : rest).trim(),
								complete: message.status === "complete",
								answered: answered.has(id),
							},
						];
					});
				})
			: [],
	);
}

/** The newest question that takes an answer now: the card the learner looks at. */
export function openAsk(conversation: Conversation): Ask | undefined {
	return asks(conversation).findLast((ask) => ask.complete && !ask.answered);
}
