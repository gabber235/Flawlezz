import { applyEvent, emptyConversation, type Conversation, type ConversationEvent, type ConversationId } from "@flawlezz/protocol";

export type ConversationListener = (event: ConversationEvent) => void;

/**
 * Owns one conversation's state and the screens watching it. All changes go through
 * `publish`, which folds the event with the shared `applyEvent` and then fans it out,
 * so the engine's state and every screen's state are built by the same rule.
 */
export class ConversationLog {
  #state: Conversation;
  readonly #listeners = new Set<ConversationListener>();

  constructor(id: ConversationId) {
    this.#state = emptyConversation(id);
  }

  get state(): Conversation {
    return this.#state;
  }

  publish(event: ConversationEvent): void {
    this.#state = applyEvent(this.#state, event);
    for (const listener of this.#listeners) listener(event);
  }

  /** Sends a snapshot to `listener` first, then every later event. Returns the unsubscribe function. */
  subscribe(listener: ConversationListener): () => void {
    listener({ type: "snapshot", conversation: this.#state });
    this.#listeners.add(listener);
    return () => this.#listeners.delete(listener);
  }
}
