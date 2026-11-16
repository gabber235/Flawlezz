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

/** Names one piece of material the learner added: a PDF, notes, a picture. */
export type MaterialId = Branded<string, "MaterialId">;
/** Names one idea on the learner's map. */
export type UnitId = Branded<string, "UnitId">;

export const materialId = (value: string) => value as MaterialId;
export const unitId = (value: string) => value as UnitId;

/** Names one region of the map: a part of an island where related ideas sit. */
export type RegionId = Branded<string, "RegionId">;
export const regionId = (value: string) => value as RegionId;

/** Names one lesson. */
export type LessonId = Branded<string, "LessonId">;
export const lessonId = (value: string) => value as LessonId;

/** Names one fact the tutor keeps about the learner. */
export type FactId = Branded<string, "FactId">;
export const factId = (value: string) => value as FactId;

/** Names one change the tutor proposed to its own teaching. */
export type TeachingId = Branded<string, "TeachingId">;
export const teachingId = (value: string) => value as TeachingId;
