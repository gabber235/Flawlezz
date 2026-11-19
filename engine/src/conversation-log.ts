import {
	applyEvent,
	type Conversation,
	type ConversationEvent,
	type ConversationId,
	emptyConversation,
} from "@flawlezz/protocol";

export type ConversationListener = (event: ConversationEvent) => void;

/**
 * Owns one conversation's state and the screens watching it. All changes go through
 * `publish`, which folds the event with the shared `applyEvent` and then fans it out,
 * so the engine's state and every screen's state are built by the same rule.
 */
export class ConversationLog {
	#state: Conversation;
	readonly #listeners = new Set<ConversationListener>();

	/** Starts empty, or from a saved conversation; a reply that was streaming when it was saved is dropped. */
	constructor(id: ConversationId, saved?: Conversation) {
		this.#state = saved
			? { id, messages: saved.messages.filter((m) => m.status === "complete") }
			: emptyConversation(id);
	}

	get state(): Conversation {
		return this.#state;
	}

	publish(event: ConversationEvent): void {
		this.#state = applyEvent(this.#state, event);
		// A listener subscribed during the fan out already has this event in its snapshot, so it is
		// left out; one unsubscribed during it gets nothing more.
		for (const listener of [...this.#listeners]) {
			if (this.#listeners.has(listener)) {
				listener(event);
			}
		}
	}

	/** Sends a snapshot to `listener` first, then every later event. Returns the unsubscribe function. */
	subscribe(listener: ConversationListener): () => void {
		listener({ type: "snapshot", conversation: this.#state });
		this.#listeners.add(listener);
		return () => this.#listeners.delete(listener);
	}
}
