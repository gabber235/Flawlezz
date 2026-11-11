declare const brand: unique symbol;
type Branded<T, Name> = T & { readonly [brand]: Name };

/** Names one conversation: the main chat, or a lesson. */
export type ConversationId = Branded<string, "ConversationId">;
/** Names one message within a conversation. Unique across the engine's lifetime. */
export type MessageId = Branded<string, "MessageId">;

export const conversationId = (value: string) => value as ConversationId;
export const messageId = (value: string) => value as MessageId;

/** The conversation every learner starts in. Lessons get their own ids. */
export const mainConversation = conversationId("main");
