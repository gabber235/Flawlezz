import type {
	ConversationId,
	LessonId,
	MaterialId,
	MessageId,
	TeachingId,
	UnitId,
} from "./ids.ts";

interface VisualBase {
	readonly kind: "visual";
	/** The tutor's name for it; showing the same name again replaces it. */
	readonly name: string;
	readonly title: string;
}

function updateMessage(
	conversation: Conversation,
	id: MessageId,
	update: (message: Message) => Message,
): Conversation {
	if (!conversation.messages.some((message) => message.id === id)) {
		return conversation;
	}
	return {
		...conversation,
		messages: conversation.messages.map((message) =>
			message.id === id ? update(message) : message,
		),
	};
}

function appendText(parts: readonly Part[], text: string): readonly Part[] {
	const last = parts.at(-1);
	if (last?.kind === "text") {
		return [...parts.slice(0, -1), { kind: "text", text: last.text + text }];
	}
	return [...parts, { kind: "text", text }];
}

/**
 * The conversation is the one model the engine and every screen share. The engine owns it;
 * screens receive a snapshot and then events, and fold them with `applyEvent`. The engine
 * folds its own events with the same function, so both sides cannot drift apart.
 */
export interface Conversation {
	readonly id: ConversationId;
	readonly messages: readonly Message[];
	/** The learner is talking: what was heard so far, and the sums worked out from it. Never saved. */
	readonly listening?: Listening;
	/** A workspace run in progress. Never saved. */
	readonly running?: Running;
	/** What the learner put in the question cards they have not locked yet, by ask name; typed or said. */
	readonly answerDrafts?: Readonly<Record<string, AnswerDraft>>;
	/**
	 * Spoken words waiting to be sent: kept when the learner stopped talking while a question card
	 * was open, or while the tutor was still replying. Locking the card takes them along as the
	 * learner's reasoning; otherwise the learner sends or drops them.
	 */
	readonly queued?: QueuedWords;
}

/**
 * A question card's answer before it is locked: the text typed or said, or that the learner
 * said they don't know (kept when they stopped talking, so Lock in or the button locks it).
 * Typing replaces it. Drafts saved before "I don't know" was kept have only `text`.
 */
export type AnswerDraft =
	| { readonly text: string; readonly dontKnow?: never }
	| { readonly dontKnow: true; readonly text?: never };

/** Spoken words not sent yet, as heard, with the sums worked out from them. */
export interface QueuedWords {
	readonly words: string;
	readonly sums: readonly HeardSum[];
}

/** The learner pressed Run or Check and the sandbox is at it; the first run of a language also downloads it. */
export interface Running {
	readonly workspace: string;
	readonly mode: "run" | "check";
}

/**
 * A sum worked out from what the learner said, such as "27 times 3". The app computes it; a
 * model only turns the words into an expression. Sums change while the learner keeps talking.
 */
export interface HeardSum {
	/** Stays the same while the sum is corrected, so a screen can animate the change. */
	readonly id: string;
	/** The expression as computed, readable, such as "27 × 3". */
	readonly expression: string;
	/** The result, formatted with its unit, such as "81" or "€ 12.50". */
	readonly value: string;
	/** What it is about, in a few words, when the learner said so. */
	readonly label?: string;
}

/** While the learner talks: the words heard so far in this turn, as the recognizer has them now. */
export interface Listening {
	readonly words: string;
	readonly sums: readonly HeardSum[];
	/** The open question card the words are filling in; missing when no card is open. */
	readonly answer?: HeardAnswer;
}

/**
 * What the words so far make of the open question card's answer. Stopping keeps it as the
 * card's draft when an answer was heard; dropping the words leaves the draft as it was.
 */
export interface HeardAnswer {
	/** The ask block's name, from `{#name}`. */
	readonly ask: string;
	/** The answer as the learner means it; missing until they gave one or the card had one. */
	readonly draft?: string;
	/** The stretch of `words` this turn's draft comes from, exactly as heard; missing until an answer was heard. */
	readonly from?: string;
	/**
	 * The learner said they don't know the answer and gave none; `draft` is missing. Shown on
	 * the card while they talk, and locked as "I don't know" only when they say to lock it in.
	 */
	readonly dontKnow?: true;
	/**
	 * The learner said to lock it in: the card locks once the sums and the draft caught up with
	 * the words, in a few seconds at most, with the draft or a heard "I don't know".
	 */
	readonly locking?: true;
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
	/** Spoken words tidied for the learner's bubble; `text` stays as heard, and the tutor reads that. */
	readonly tidied?: string;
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
	/** What they said out loud while answering, as the app heard it, when they answered by talking. */
	readonly said?: string;
	/** `said` tidied for the learner's bubble; the tutor reads `said`. */
	readonly tidied?: string;
}

/**
 * The tutor's verdict on a locked answer, when it earned one: `spot-on` for a right answer
 * with the right reasons, `close` for nearly there. Screens show it on the answer, with
 * juice to match; a wrong answer gets no verdict, only the tutor's reply.
 */
export interface VerdictPart {
	readonly kind: "verdict";
	readonly ask: string;
	readonly verdict: Verdict;
}

export type Verdict = "spot-on" | "close";

/** A lesson the tutor started: screens draw it live from the library, and open it. */
export interface LessonPart {
	readonly kind: "lesson";
	readonly lesson: LessonId;
}

/**
 * A visual the tutor showed: a small scene script for the app's visual kit, run in a sandbox,
 * or the learner's own map, closed in on some ideas. It shows beside the chat (under it on a
 * phone), and stays in the chat as a card that brings it back.
 */
export type VisualPart = SceneVisual | MapVisual | WorkspaceVisual | PadVisual;

export interface SceneVisual extends VisualBase {
	readonly code: string;
	readonly map?: undefined;
	readonly workspace?: undefined;
	readonly pad?: undefined;
}

/** The map, drawn live from the library: ideas the learner now knows light up. */
export interface MapVisual extends VisualBase {
	readonly map: { readonly focus: readonly UnitId[] };
	readonly code?: undefined;
	readonly workspace?: undefined;
	readonly pad?: undefined;
}

/** A place where the learner writes code and runs it, in nearly any language. */
export interface WorkspaceVisual extends VisualBase {
	readonly workspace: Workspace;
	readonly code?: undefined;
	readonly map?: undefined;
	readonly pad?: undefined;
}

/** A pad where the learner works something out in formulas, a line at a time, and sends it to the tutor. */
export interface PadVisual extends VisualBase {
	readonly pad: Pad;
	readonly code?: undefined;
	readonly map?: undefined;
	readonly workspace?: undefined;
}

/** The tutor's starting point: the lines the pad opens with, in LaTeX, such as the equation to solve. The learner can change them. */
export interface Pad {
	readonly lines: readonly string[];
}

/**
 * The tutor's starting point: the language's container image, the files the learner edits, the
 * command Run uses, and optionally a check, the tutor's own files and command, that Check runs
 * next to the learner's files. The check passes when its command exits 0.
 */
export interface Workspace {
	/** What the learner sees, such as Python or Rust. */
	readonly language: string;
	readonly image: string;
	readonly files: Readonly<Record<string, string>>;
	readonly run: readonly string[];
	readonly check?: {
		readonly files: Readonly<Record<string, string>>;
		readonly command: readonly string[];
	};
}

/** What came out of a run, or why it could not run. `exit` is null when it was stopped at its time limit. */
export type CodeResult =
	| {
			readonly ok: true;
			readonly exit: number | null;
			readonly stdout: string;
			readonly stderr: string;
			readonly truncated: boolean;
			readonly timedOut: boolean;
			readonly millis: number;
	  }
	| { readonly ok: false; readonly error: string };

/** The tutor ran code for itself, to work something out; the learner sees a card that opens to the code and what came out. */
export interface TutorCodePart {
	readonly kind: "tutor-code";
	readonly language: string;
	readonly files: Readonly<Record<string, string>>;
	readonly command: readonly string[];
	readonly result: CodeResult;
}

/** The learner ran their files in a workspace: Run (their command) or Check (the tutor's). The tutor reads along. */
export interface CodeRunPart {
	readonly kind: "code-run";
	readonly workspace: string;
	readonly mode: "run" | "check";
	readonly files: Readonly<Record<string, string>>;
	readonly result: CodeResult;
}

/**
 * The learner sent their working from a pad, for the tutor to reply to: the whole pad as it was,
 * typed lines in LaTeX, handwriting, or both. What it changed is `padChange` from the send before.
 */
export interface PadSentPart {
	readonly kind: "pad-sent";
	readonly pad: string;
	/** May be empty when they only wrote by hand. */
	readonly lines: readonly string[];
	readonly drawing?: Drawing;
}

/** What a pad's content changed since the send before it, if any: its typed lines, its handwriting. */
export function padChange(
	before: Pick<PadSentPart, "lines" | "drawing"> | undefined,
	now: Pick<PadSentPart, "lines" | "drawing">,
): { readonly lines: boolean; readonly drawing: boolean } {
	const same = <T>(
		a: readonly T[],
		b: readonly T[],
		equal: (x: T, y: T) => boolean,
	) =>
		a.length === b.length &&
		a.every((x, i) => {
			const y = b[i];
			return y !== undefined && equal(x, y);
		});
	const sameStroke = (a: InkStroke, b: InkStroke) =>
		a.pen === b.pen && same(a.points, b.points, (x, y) => x === y);
	return {
		lines: !same(before?.lines ?? [], now.lines, (x, y) => x === y),
		drawing: !same(
			before?.drawing?.strokes ?? [],
			now.drawing?.strokes ?? [],
			sameStroke,
		),
	};
}

/**
 * The pad's latest send in `messages` since the pad was last shown: what the next send from it is
 * compared with. Undefined when nothing was sent from this showing yet.
 */
export function lastPadSend(
	messages: readonly Message[],
	pad: string,
): PadSentPart | undefined {
	for (const message of [...messages].reverse()) {
		for (const part of message.parts) {
			if (part.kind === "pad-sent" && part.pad === pad) {
				return part;
			}
			if (part.kind === "visual" && part.name === pad) {
				return undefined;
			}
		}
	}
	return undefined;
}

/** Handwriting: strokes on a page 1000 units wide, in the order drawn. */
export interface Drawing {
	readonly strokes: readonly InkStroke[];
}

/**
 * One stroke: a flat list of x, y and pressure (0 to 1) triples, in a pen. "ink" is the
 * screen's own ink colour and "accent" its accent; a "marker" is see through and lies under the
 * other ink.
 */
export interface InkStroke {
	readonly pen: InkPen;
	readonly points: readonly number[];
}

export type InkPen = "ink" | "accent" | "marker";

/** How much handwriting one send may carry: strokes on a page, and x, y and pressure triples in a stroke. */
export const inkLimits = { strokes: 1000, points: 2000 } as const;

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
		| {
				readonly kind: "material";
				readonly material: MaterialId;
				readonly name: string;
				readonly where: string;
		  }
		| {
				readonly kind: "web";
				readonly url: string;
				readonly site: string;
				readonly title: string;
		  };
}

/** A change the tutor proposed to its teaching: screens draw it live from the library. */
export interface TeachingPart {
	readonly kind: "teaching";
	readonly change: TeachingId;
}

/** The sums worked out while the learner spoke this message, kept with it. */
export interface SumsPart {
	readonly kind: "sums";
	readonly sums: readonly HeardSum[];
}

export type Part =
	| TextPart
	| MaterialPart
	| ReadingPart
	| AnswerPart
	| LessonPart
	| VisualPart
	| VisualClosedPart
	| SourcePart
	| SumsPart
	| TeachingPart
	| VerdictPart
	| CodeRunPart
	| TutorCodePart
	| PadSentPart;

/** Why a reply was removed before it completed. */
export type DropReason = "failed" | "stopped";

export type ConversationEvent =
	| { readonly type: "snapshot"; readonly conversation: Conversation }
	| { readonly type: "message-added"; readonly message: Message }
	| {
			readonly type: "text-appended";
			readonly messageId: MessageId;
			readonly text: string;
	  }
	| { readonly type: "message-completed"; readonly messageId: MessageId }
	/** The queued spoken words changed; missing when they were sent, taken along or dropped. */
	| { readonly type: "words-queued"; readonly queued?: QueuedWords }
	/** A question card's draft changed; missing when it was cleared. */
	| {
			readonly type: "answer-drafted";
			readonly ask: string;
			readonly draft?: AnswerDraft;
	  }
	/** A spoken message's words, tidied for its bubble. */
	| {
			readonly type: "text-tidied";
			readonly messageId: MessageId;
			readonly text: string;
	  }
	| {
			readonly type: "message-dropped";
			readonly messageId: MessageId;
			readonly reason: DropReason;
			readonly detail?: string | undefined;
	  }
	/** What is heard while the learner talks changed; missing when they stopped. */
	| { readonly type: "listening"; readonly listening?: Listening }
	| { readonly type: "running"; readonly running?: Running };

/** A main chat from an earlier opening of the app, to look back at. */
export interface ChatSummary {
	readonly conversation: ConversationId;
	/** When the app was opened for it, in milliseconds since the epoch. */
	readonly startedAt: number;
	/** The learner's first words in it. */
	readonly preview: string;
	/** How many times the learner wrote or spoke in it. */
	readonly turns: number;
}

/** What the engine streams on /chats/events. */
export interface ChatsEvent {
	readonly type: "chats";
	readonly chats: readonly ChatSummary[];
}

export const emptyConversation = (id: ConversationId): Conversation => ({
	id,
	messages: [],
});

/**
 * Returns the conversation after `event`, without mutating the input. Events about a message
 * the receiver does not have are ignored, so a late or duplicated event cannot corrupt state.
 */
export function applyEvent(
	conversation: Conversation,
	event: ConversationEvent,
): Conversation {
	switch (event.type) {
		case "snapshot":
			return event.conversation;
		case "message-added":
			return {
				...conversation,
				messages: [...conversation.messages, event.message],
			};
		case "text-appended":
			return updateMessage(conversation, event.messageId, (message) => ({
				...message,
				parts: appendText(message.parts, event.text),
			}));
		case "message-completed":
			return updateMessage(conversation, event.messageId, (message) => ({
				...message,
				status: "complete",
			}));
		case "words-queued": {
			const { queued: _, ...rest } = conversation;
			return event.queued ? { ...rest, queued: event.queued } : rest;
		}
		case "answer-drafted": {
			const { [event.ask]: _, ...rest } = conversation.answerDrafts ?? {};
			const drafts = event.draft ? { ...rest, [event.ask]: event.draft } : rest;
			const { answerDrafts: __, ...without } = conversation;
			return Object.keys(drafts).length > 0
				? { ...without, answerDrafts: drafts }
				: without;
		}
		case "text-tidied": {
			// The spoken words of a message: its text, or what was said with a locked answer.
			const tidied = event.text;
			return updateMessage(conversation, event.messageId, (message) => {
				const at = message.parts.findIndex(
					(part) =>
						part.kind === "text" ||
						(part.kind === "answer" && part.said !== undefined),
				);
				return {
					...message,
					parts: message.parts.map((part, index) =>
						index === at && (part.kind === "text" || part.kind === "answer")
							? { ...part, tidied }
							: part,
					),
				};
			});
		}
		case "message-dropped":
			return {
				...conversation,
				messages: conversation.messages.filter(
					(message) => message.id !== event.messageId,
				),
			};
		case "listening": {
			const { listening: _, ...rest } = conversation;
			return event.listening ? { ...rest, listening: event.listening } : rest;
		}
		case "running": {
			const { running: _, ...rest } = conversation;
			return event.running ? { ...rest, running: event.running } : rest;
		}
	}
}

/** The plain text of a message, for model context and screen readers. */
export const messageText = (message: Message) =>
	message.parts
		.filter((part): part is TextPart => part.kind === "text")
		.map((part) => part.text)
		.join("");
