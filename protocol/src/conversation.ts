import type { ConversationId, LessonId, MaterialId, MessageId } from "./ids.ts";

/**
 * The conversation is the one model the engine and every screen share. The engine owns it;
 * screens receive a snapshot and then events, and fold them with `applyEvent`. The engine
 * folds its own events with the same function, so both sides cannot drift apart.
 */
export interface Conversation {
  readonly id: ConversationId;
  readonly messages: readonly Message[];
}

export type Role = "learner" | "tutor";

/** A tutor message is `streaming` until it completes; dropped messages are removed instead. */
export type MessageStatus = "streaming" | "complete";

export interface Message {
  readonly id: MessageId;
  readonly role: Role;
  readonly status: MessageStatus;
  readonly parts: readonly Part[];
}

export interface TextPart {
  readonly kind: "text";
  readonly text: string;
}

/** Material the learner added, shown in their message. */
export interface MaterialPart {
  readonly kind: "material";
  readonly material: MaterialId;
  readonly name: string;
}

/** The tutor reading material: screens draw it live from the library. */
export interface ReadingPart {
  readonly kind: "reading";
  readonly material: MaterialId;
}

/** The learner's locked answer to a question the tutor asked with an ask block. */
export interface AnswerPart {
  readonly kind: "answer";
  /** The ask block's name, from `{#name}`. */
  readonly ask: string;
  readonly text: string;
  /** They chose "I don't know"; `text` is empty. */
  readonly dontKnow?: true;
}

/** A lesson the tutor started: screens draw it live from the library, and open it. */
export interface LessonPart {
  readonly kind: "lesson";
  readonly lesson: LessonId;
}

/**
 * A visual the tutor drew: a small scene script for the app's visual kit, run in a sandbox.
 * It shows beside the chat, and stays in the chat as a card that brings it back.
 */
export interface VisualPart {
  readonly kind: "visual";
  /** The tutor's name for it; showing the same name again replaces it. */
  readonly name: string;
  readonly title: string;
  readonly code: string;
}

/** The tutor took a visual away; its card stays. */
export interface VisualClosedPart {
  readonly kind: "visual-closed";
  readonly name: string;
}

/**
 * A quote the tutor showed, checked word for word against where it came from: the learner's
 * material, or a page the tutor read. The tutor picks the quote; the app vouches it is real.
 */
export interface SourcePart {
  readonly kind: "source";
  readonly quote: string;
  /** The quote in the learner's language, when the source's language differs. */
  readonly translation?: string;
  readonly origin:
    | { readonly kind: "material"; readonly material: MaterialId; readonly name: string; readonly where: string }
    | { readonly kind: "web"; readonly url: string; readonly site: string; readonly title: string };
}

export type Part = TextPart | MaterialPart | ReadingPart | AnswerPart | LessonPart | VisualPart | VisualClosedPart | SourcePart;

/** Why a reply was removed before it completed. */
export type DropReason = "failed" | "stopped";

export type ConversationEvent =
  | { readonly type: "snapshot"; readonly conversation: Conversation }
  | { readonly type: "message-added"; readonly message: Message }
  | { readonly type: "text-appended"; readonly messageId: MessageId; readonly text: string }
  | { readonly type: "message-completed"; readonly messageId: MessageId }
  | { readonly type: "message-dropped"; readonly messageId: MessageId; readonly reason: DropReason; readonly detail?: string };

export const emptyConversation = (id: ConversationId): Conversation => ({ id, messages: [] });

/**
 * Returns the conversation after `event`, without mutating the input. Events about a message
 * the receiver does not have are ignored, so a late or duplicated event cannot corrupt state.
 */
export function applyEvent(conversation: Conversation, event: ConversationEvent): Conversation {
  switch (event.type) {
    case "snapshot":
      return event.conversation;
    case "message-added":
      return { ...conversation, messages: [...conversation.messages, event.message] };
    case "text-appended":
      return updateMessage(conversation, event.messageId, (message) => ({ ...message, parts: appendText(message.parts, event.text) }));
    case "message-completed":
      return updateMessage(conversation, event.messageId, (message) => ({ ...message, status: "complete" }));
    case "message-dropped":
      return { ...conversation, messages: conversation.messages.filter((message) => message.id !== event.messageId) };
  }
}

function updateMessage(conversation: Conversation, id: MessageId, update: (message: Message) => Message): Conversation {
  if (!conversation.messages.some((message) => message.id === id)) return conversation;
  return { ...conversation, messages: conversation.messages.map((message) => (message.id === id ? update(message) : message)) };
}

function appendText(parts: readonly Part[], text: string): readonly Part[] {
  const last = parts.at(-1);
  if (last?.kind === "text") return [...parts.slice(0, -1), { kind: "text", text: last.text + text }];
  return [...parts, { kind: "text", text }];
}

/** The plain text of a message, for model context and screen readers. */
export const messageText = (message: Message) =>
  message.parts
    .filter((part): part is TextPart => part.kind === "text")
    .map((part) => part.text)
    .join("");
