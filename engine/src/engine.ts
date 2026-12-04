import {
	conversationId,
	mainConversation,
	messageText,
	messageId,
	onMap,
	lastPadSend,
	padChange,
	type AnswerDraft,
	type ChatSummary,
	type Command,
	type Device,
	type CommandResult,
	type Conversation,
	type ConversationEvent,
	type ConversationId,
	type DropReason,
	type QueuedWords,
	type HeardAnswer,
	type HeardSum,
	type Listening,
	type Lesson,
	type LessonId,
	type MessageId,
	type CodeResult,
	type Part,
	type VisualPart,
	type Library,
	type MaterialId,
	type Setup,
} from "@flawlezz/protocol";
import type { AiSetup } from "./ai-setup.ts";
import { refuse } from "./refusal.ts";
import {
	ConversationLog,
	type ConversationListener,
} from "./conversation-log.ts";
import {
	chatKey,
	isChatKey,
	memoryConversationStore,
	type ConversationStore,
} from "./conversation-store.ts";
import { MaterialProblem, type IncomingFile } from "./library/extract.ts";
import type { LibraryListener, MaterialLibrary } from "./library/library.ts";
import { findUnit } from "./library/map.ts";
import type {
	AssistantMessage,
	Message,
	ToolCall,
	TutorModel,
} from "./model.ts";
import type { Page } from "./page.ts";
import { openSources, quotes, type OpenSources } from "./sources.ts";
import { eagerSums, type EagerSums } from "./sums.ts";
import { asks, openAsk } from "./asks.ts";
import {
	eagerAnswer,
	saysLock,
	withoutLock,
	type EagerAnswer,
} from "./heard-answer.ts";
import { tidyWords } from "./tidy.ts";
import { noCode, type CodeService } from "./code-setup.ts";
import type { Availability } from "./code-runner.ts";
import type { WebSearch } from "./web-search.ts";
import {
	closeVisualTool,
	editMapTool,
	finishLessonTool,
	markAnswerTool,
	noteKnowledgeTool,
	quoteTool,
	readMaterialTool,
	rememberTool,
	runToolCall,
	showMapTool,
	runCodeTool,
	showPadTool,
	showVisualTool,
	showWorkspaceTool,
	sourceTools,
	startLessonTool,
	teachingTools,
	type TutorTool,
} from "./tutor-tools.ts";
import {
	codeRunNote,
	padNote,
	padNotePrefix,
	comingBackNote,
	ownRunText,
	deviceLine,
	lessonBrief,
	lessonSystemPrompt,
	libraryContext,
	setupLine,
	since,
	todayLine,
	tutorSystemPrompt,
	welcomeText,
} from "./tutor-voice.ts";
import { logProblem } from "./log.ts";
import { type Journal, noJournal } from "./journal.ts";

/**
 * One conversation's state inside the engine. The log is what screens see; the transcript
 * is what the model sees, including parts screens never get (thinking, tool calls).
 */
interface Session {
	readonly log: ConversationLog;
	readonly transcript: Message[];
	/** The main chat, or the lesson this conversation belongs to, with the prompt it was opened with. */
	readonly place:
		| { readonly kind: "main" }
		| {
				readonly kind: "lesson";
				readonly lesson: LessonId;
				readonly prompt: string;
		  };
	turn?: AbortController | undefined;
	/** The tutor message the running turn writes into; a card shown mid turn ends it and the turn carries on in a new one below. */
	reply?:
		| { readonly id: MessageId; wrote: boolean; readonly after: boolean }
		| undefined;
	/** Visuals reported broken; each gets one turn to be fixed, so a scene that keeps failing cannot loop. */
	readonly brokenVisuals: Set<string>;
	/** Pages the tutor read here, by address, so its quotes from them can be checked. */
	readonly pages: Map<string, Page>;
	/** The learner is talking: what is heard, the sums worked out from it, and the open card's live draft. */
	hearing?: Hearing | undefined;
	/**
	 * The engine ended the spoken turn itself (a lock). The recognizer may still send what it heard
	 * until the screen catches up, so hears are ignored until a new turn starts (the screen opens
	 * every turn with empty words) or the screen stops this one.
	 */
	ended?: boolean;
	/** Where the learner last did something here; the tutor arranges its replies for it. */
	device: Device;
	/**
	 * Notes for the tutor that came in while it was replying, such as a run it reads along with.
	 * They join the transcript when the turn ends, never between a tool call and its result.
	 */
	readonly quiet: string[];
}

/** Streams one round of the model's reply into the log: the message it finished, or why the turn ends. */
type Round = { readonly reply: AssistantMessage } | Ended;

/** Why a turn ends before it is complete. */
interface Ended {
	readonly reason: DropReason;
	readonly detail?: string | undefined;
}

type ModelContext = Parameters<TutorModel>[0];

/** The tutor message the running turn writes into; there is one from the start of a turn to its end. */
function currentReply(session: Session): NonNullable<Session["reply"]> {
	if (!session.reply) {
		throw new Error("no turn is running, so there is no reply to write into");
	}
	return session.reply;
}

function appendText(session: Session, text: string): void {
	session.log.publish({
		type: "text-appended",
		messageId: currentReply(session).id,
		text,
	});
}

/** Writes streamed text into the reply; text after a tool round starts a new paragraph. */
function appendDelta(
	session: Session,
	delta: string,
	separated: boolean,
): void {
	if (!separated) {
		appendText(session, "\n\n");
	}
	appendText(session, delta);
	currentReply(session).wrote = true;
}

async function streamRound(
	session: Session,
	model: TutorModel,
	context: ModelContext,
	signal: AbortSignal,
): Promise<Round> {
	let reply: AssistantMessage | undefined;
	let separated = !currentReply(session).wrote;
	for await (const event of model(context, signal)) {
		if (event.type === "text_delta" && event.delta) {
			appendDelta(session, event.delta, separated);
			separated = true;
		} else if (event.type === "done") {
			reply = event.message;
		} else if (event.type === "error") {
			return signal.aborted || event.reason === "aborted"
				? { reason: "stopped" }
				: { reason: "failed", detail: event.error.errorMessage };
		}
	}
	return reply
		? { reply }
		: { reason: "failed", detail: "the reply ended before it was finished" };
}

/** Why a run cannot start, or the workspace it will run and the check that goes with it. */
function planRun(
	conversation: Conversation,
	command: CommandOf<"run-code">,
	availability: Availability,
	replying: boolean,
):
	| Refusal
	| { readonly workspace: Workspace; readonly check: Workspace["check"] } {
	if (!availability.available) {
		return refuse("no-code-runner", availability.reason);
	}
	const workspace = shownVisual(conversation, command.workspace)?.part
		.workspace;
	if (!workspace) {
		return refuse(
			"unknown-visual",
			`no workspace called "${command.workspace}"`,
		);
	}
	const stranger = Object.keys(command.files).find(
		(path) => !Object.hasOwn(workspace.files, path),
	);
	if (stranger !== undefined) {
		return refuse("invalid-command", `the workspace has no file "${stranger}"`);
	}
	const check = command.mode === "check" ? workspace.check : undefined;
	if (command.mode === "check" && !check) {
		return refuse("invalid-command", "this workspace has no check");
	}
	if (check && replying) {
		return stillReplying();
	}
	if (conversation.running) {
		return refuse("busy", "the last run is still going");
	}
	return { workspace, check };
}

/** What a pad send adds up to once checked: its lines, handwriting, what changed, and the picture the tutor gets. */
interface PadSend {
	readonly lines: string[];
	readonly hand: CommandOf<"send-pad">["handwriting"];
	readonly change: ReturnType<typeof padChange>;
	readonly picture: string | undefined;
}

function readPad(
	conversation: Conversation,
	command: CommandOf<"send-pad">,
	tutorSeesImages: boolean,
): Refusal | PadSend {
	if (!shownVisual(conversation, command.pad)?.part.pad) {
		return refuse("unknown-visual", `no pad called "${command.pad}"`);
	}
	const lines = command.lines.map((line) => line.trim()).filter(Boolean);
	const hand = command.handwriting;
	if (lines.length === 0 && !hand) {
		return refuse("invalid-command", "the pad is empty");
	}
	const change = padChange(lastPadSend(conversation.messages, command.pad), {
		lines,
		...(hand ? { drawing: hand.drawing } : {}),
	});
	if (!(change.lines || change.drawing)) {
		return refuse("invalid-command", "nothing changed since the last send");
	}
	// Handwriting the tutor already has needs no picture; new handwriting does, when the tutor can see it.
	const pictured = hand !== undefined && change.drawing && tutorSeesImages;
	const picture = pictured ? hand.png : undefined;
	if (pictured && (picture === undefined || !isPng(picture))) {
		return refuse(
			"invalid-command",
			"new handwriting needs its picture as a PNG",
		);
	}
	return { lines, hand, change, picture };
}

function handwritingSeen(
	hand: PadSend["hand"],
	picture: string | undefined,
): "none" | "pictured" | "unseen" {
	if (!hand) {
		return "none";
	}
	return picture ? "pictured" : "unseen";
}

function padPart(pad: string, lines: string[], hand: PadSend["hand"]): Part {
	return {
		kind: "pad-sent",
		pad,
		lines,
		...(hand ? { drawing: hand.drawing } : {}),
	};
}

function padContent(note: string, picture: string | undefined): UserContent {
	return picture
		? [
				{ type: "text", text: note },
				{ type: "image", data: picture, mimeType: "image/png" },
			]
		: note;
}

type CommandOf<T extends Command["type"]> = Extract<Command, { type: T }>;
type Workspace = NonNullable<VisualPart["workspace"]>;
type Refusal = Extract<CommandResult, { ok: false }>;
type UserContent = Extract<Message, { role: "user" }>["content"];

const stillReplying = () => refuse("busy", "the tutor is still replying");
const noModelConnected = () =>
	refuse("not-connected", "connect an AI model first");

/** What the tutor is told when a stopped lesson reopens. */
function cameBackNote(restored: boolean, away: string): string {
	if (!restored) {
		return "(I came back to this lesson. What we said in it before is not available, so pick up from what is noted about me.)";
	}
	const long = away.includes("day") || away.includes("week");
	return `(I came back to the lesson, ${away} after stopping.${long ? " Check briefly what stuck before carrying on, or replan." : ""})`;
}

/** Characters of material a lesson is briefed with: plenty for one idea, small next to a model's context. */
const lessonSourceBudget = 24_000;

/** What a spoken turn leaves as the card's draft: a heard answer, a said "I don't know", or nothing. */
function heardDraft(answer: HeardAnswer): AnswerDraft | undefined {
	if (answer.dontKnow) {
		return { dontKnow: true };
	}
	return answer.draft && answer.from !== undefined
		? { text: answer.draft }
		: undefined;
}

/** What a card holds while the learner talks: what was heard, else its saved draft, a kept "I don't know" too. */
function cardHolds(
	answer: HeardAnswer,
	saved: AnswerDraft | undefined,
): { readonly dontKnow: boolean; readonly text: string | undefined } {
	if (answer.dontKnow || answer.draft !== undefined) {
		return { dontKnow: answer.dontKnow === true, text: answer.draft };
	}
	return { dontKnow: saved?.dontKnow === true, text: saved?.text };
}

/** How long ending a spoken turn waits for the card's draft to catch up with the words, in milliseconds. */
const draftWait = 3000;

/** Settles when `promise` does or after `ms`, whichever is first: true when `promise` settled in time. */
async function within(promise: Promise<void>, ms: number): Promise<boolean> {
	let timer: ReturnType<typeof setTimeout> | undefined;
	const done = await Promise.race([
		promise.then(() => true),
		new Promise<false>((resolve) => {
			timer = setTimeout(() => resolve(false), ms);
		}),
	]);
	clearTimeout(timer);
	return done;
}

/** A turn stops calling tools after this many rounds, so a looping model cannot run up costs. */
const maxToolRounds = 6;

/** The learner is talking: the sums, the open card's live draft, and whether a lock is being made. */
interface Hearing {
	readonly sums: EagerSums;
	answer?: EagerAnswer | undefined;
	locking?: boolean;
}

/** The queued words with the newest ones added. */
function withQueued(
	queued: QueuedWords | undefined,
	words: string,
	sums: readonly HeardSum[],
): QueuedWords {
	return {
		words: queued ? `${queued.words} ${words}` : words,
		sums: [...(queued?.sums ?? []), ...sums],
	};
}

/** A locked answer as the learner's message shows it, and as the tutor reads it, with what they said while answering. */
function lockedAnswer(
	ask: string,
	given: string | undefined,
	text: string,
	spoken: QueuedWords | undefined,
): {
	readonly said: string | undefined;
	readonly parts: Part[];
	readonly note: string;
} {
	const said = spoken?.words || undefined;
	const sums = spoken?.sums ?? [];
	const part: Part = {
		kind: "answer",
		ask,
		text,
		...(given === undefined ? { dontKnow: true as const } : {}),
		...(said ? { said } : {}),
	};
	const parts: Part[] =
		said && sums.length > 0 ? [part, { kind: "sums", sums }] : [part];
	const locked = `(My locked answer to ${ask}: ${given === undefined ? "I don't know." : text})`;
	return {
		said,
		parts,
		note: said ? `${locked}\n${spokenNote(said, sums)}` : locked,
	};
}

/** A spoken message as the tutor sees it: the words as heard, and the sums the app showed with them. */
function spokenNote(words: string, sums: readonly HeardSum[]): string {
	const shown = sums
		.map(
			(sum) =>
				`${sum.label ? `${sum.label}: ` : ""}${sum.expression} = ${sum.value}`,
		)
		.join("; ");
	return `(Spoken; as the app heard it:) ${words}${shown ? `\n(The app worked out and showed: ${shown})` : ""}`;
}

/** A tutor message the engine wrote itself, in the transcript so the model knows it was said. */
function spokenByTutor(text: string, at: number): Message {
	return {
		role: "assistant",
		content: [{ type: "text", text }],
		api: "flawlezz",
		provider: "flawlezz",
		model: "welcome",
		usage: {
			input: 0,
			output: 0,
			cacheRead: 0,
			cacheWrite: 0,
			totalTokens: 0,
			cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
		},
		stopReason: "stop",
		timestamp: at,
	};
}

/** What the list of earlier chats shows for one; undefined for a chat the learner never wrote in. */
function summarizeChat(
	key: string,
	conversation: Conversation,
): ChatSummary | undefined {
	const said = conversation.messages.filter(
		(m) => m.role === "learner" && messageText(m).trim() !== "",
	);
	const [first] = said;
	if (first === undefined) {
		return undefined;
	}
	return {
		conversation: conversationId(key),
		startedAt: Number(key.slice("chat-".length)),
		preview: messageText(first).trim().slice(0, 160),
		turns: said.length,
	};
}

/** The visual on screen under `name`: the latest one shown with it, and the index of its message. */
function shownVisual(
	state: Pick<Conversation, "messages">,
	name: string,
): { readonly part: VisualPart; readonly index: number } | undefined {
	for (let index = state.messages.length - 1; index >= 0; index--) {
		const part = state.messages[index]?.parts.find(
			(p): p is VisualPart => p.kind === "visual" && p.name === name,
		);
		if (part) {
			return { part, index };
		}
	}
	return undefined;
}

/**
 * Takes earlier pictures of a pad out of the transcript once a newer one comes: each send is the
 * whole pad, so only the newest picture is needed, and every picture goes to the model each turn.
 */
function forgetPadPictures(transcript: Message[], pad: string): void {
	const from = padNotePrefix(pad);
	transcript.forEach((message, index) => {
		if (message.role !== "user" || typeof message.content === "string") {
			return;
		}
		if (
			!(
				message.content.some(
					(c) => c.type === "text" && c.text.startsWith(from),
				) && message.content.some((c) => c.type === "image")
			)
		) {
			return;
		}
		transcript[index] = {
			...message,
			content: message.content.map((c) =>
				c.type === "image"
					? {
							type: "text",
							text: "(A newer picture of this pad replaced this one.)",
						}
					: c,
			),
		};
	});
}

/** Whether base64 `data` starts like a PNG file. */
function isPng(data: string): boolean {
	const head = Buffer.from(data.slice(0, 12), "base64");
	return (
		head.length >= 8 &&
		head
			.subarray(0, 8)
			.equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
	);
}

/** The result of adding material: its id, or why it was not taken. */
export type AddMaterialResult =
	| { readonly ok: true; readonly material: MaterialId }
	| Extract<CommandResult, { ok: false }>;

export interface EngineOptions {
	readonly ai: AiSetup;
	readonly library: MaterialLibrary;
	/** Makes message ids. Defaults to random UUIDs. */
	readonly newId?: () => string;
	/** Keeps conversations across restarts. Defaults to memory only. */
	readonly conversations?: ConversationStore;
	/** The time, in milliseconds since the epoch. */
	readonly now?: (() => number) | undefined;
	/** How the tutor searches the whole web, as the learner set it up. */
	readonly search: WebSearch;
	/** Wikipedia, arXiv and the web. Defaults to the real ones, searching the web through `search`. */
	readonly sources?: OpenSources;
	/** Runs the learner's code in the Workspace, once turned on in settings. Defaults to none, which keeps workspaces out of the tutor's tools. */
	readonly code?: CodeService;
	/** Where what happens in conversations is recorded for looking back. Defaults to nowhere. */
	readonly journal?: Journal;
}

export type SetupListener = (setup: Setup) => void;

export interface Engine {
	/** Runs a command from `device` (the Mac when left out). A `say` returns once the reply has started; watch the conversation for the rest. */
	execute: (command: Command, device?: Device) => Promise<CommandResult>;
	conversation: (id: ConversationId) => Conversation | undefined;
	/** Sends a snapshot, then every event. Returns the unsubscribe function, or undefined for an unknown conversation. */
	subscribe: (
		id: ConversationId,
		listener: ConversationListener,
	) => (() => void) | undefined;
	readonly setup: Setup;
	/** Sends the current setup, then every change. Returns the unsubscribe function. */
	subscribeSetup: (listener: SetupListener) => () => void;
	/**
	 * Takes material the learner added in a conversation: it shows there with a live reading
	 * card, reading starts in the background, and the tutor replies while it reads.
	 */
	addMaterial: (
		id: ConversationId,
		file: IncomingFile,
	) => Promise<AddMaterialResult>;
	readonly library: Library;
	/** Sends the current library, then every change. Returns the unsubscribe function. */
	subscribeLibrary: (listener: LibraryListener) => () => void;
	/** Sends the main chats from earlier openings, newest first, once they are read. Returns the unsubscribe function. */
	subscribeChats: (
		listener: (chats: readonly ChatSummary[]) => void,
	) => () => void;
	/** An earlier main chat as it was saved, read only; undefined when there is none by that id. */
	pastChat: (id: ConversationId) => Promise<Conversation | undefined>;
}

export function createEngine({
	ai,
	library,
	newId = () => crypto.randomUUID(),
	conversations = memoryConversationStore(),
	now = Date.now,
	search,
	sources = openSources({ web: search }),
	code = noCode,
	journal = noJournal,
}: EngineOptions): Engine {
	const startedAt = now();
	// Every opening of the app is a fresh main chat, saved under its own key; the tutor remembers through the library.
	const mainKey = chatKey(startedAt);

	/** A session saved whenever a message lands, so a restart loses at most the reply being written. */
	const newSession = (
		id: ConversationId,
		key: string,
		place: Session["place"],
		saved?: { conversation: Conversation; transcript: readonly Message[] },
	): Session => {
		const session: Session = {
			log: new ConversationLog(id, saved?.conversation),
			transcript: [...(saved?.transcript ?? [])],
			place,
			brokenVisuals: new Set(),
			pages: new Map(),
			device: "mac",
			quiet: [],
		};
		session.log.subscribe((event) => {
			// Streamed text is recorded once, whole, when its message completes.
			if (event.type === "snapshot" || event.type === "text-appended") {
				return;
			}
			const completed =
				event.type === "message-completed"
					? session.log.state.messages.find((m) => m.id === event.messageId)
					: undefined;
			journal.record({
				kind: "event",
				conversation: id,
				event,
				...(completed ? { message: completed } : {}),
			});
		});
		let saving = Promise.resolve();
		session.log.subscribe((event) => {
			// Streaming text and what is heard change many times a second; neither is worth a save on its own.
			if (
				event.type === "snapshot" ||
				event.type === "text-appended" ||
				event.type === "listening" ||
				event.type === "running"
			) {
				return;
			}
			const { listening: _, running: __, ...conversation } = session.log.state;
			const snapshot = { conversation, transcript: [...session.transcript] };
			saving = saving
				.then(() => conversations.save(key, snapshot))
				.catch((error) => logProblem(`could not save ${key}:`, error));
		});
		return session;
	};
	const main = newSession(mainConversation, mainKey, { kind: "main" });

	// Earlier main chats, read once: today's chat joins them the next time the app opens.
	let pastChats: readonly ChatSummary[] | undefined;
	const chatListeners = new Set<(chats: readonly ChatSummary[]) => void>();
	async function listEarlierChats(): Promise<void> {
		const keys = await conversations.chatKeys();
		const found = await Promise.all(
			keys
				.filter((key) => key !== mainKey)
				.map(async (key) => {
					const saved = await conversations.load(key);
					return saved && summarizeChat(key, saved.conversation);
				}),
		);
		// Newest first: the store lists chats oldest first.
		const summaries = found
			.filter((summary): summary is ChatSummary => summary !== undefined)
			.reverse();
		pastChats = summaries;
		for (const listener of chatListeners) {
			listener(summaries);
		}
	}
	listEarlierChats().catch((error) =>
		logProblem("could not list the earlier chats:", error),
	);
	const sessions = new Map<ConversationId, Session>([[mainConversation, main]]);
	let greeted = false;

	// A connected tutor opens the fresh chat: the welcome the first time, a welcome back once there is something to come back to.
	ai.subscribe((setup) => {
		library.modelChanged();
		search.aiChanged(setup.ai.connected.map((p) => p.id));
		if (
			!setup.ai.model ||
			greeted ||
			main.turn ||
			main.log.state.messages.length > 0
		) {
			return;
		}
		greeted = true;
		const { materials, units, lessons } = library.library;
		if (materials.length === 0 && units.length === 0 && lessons.length === 0) {
			main.log.publish({
				type: "message-added",
				message: {
					id: messageId(newId()),
					role: "tutor",
					status: "complete",
					parts: [{ kind: "text", text: welcomeText }],
				},
			});
			main.transcript.push(spokenByTutor(welcomeText, now()));
			return;
		}
		welcomeBack().catch((error) =>
			logProblem("could not welcome the learner back:", error),
		);
	});

	async function welcomeBack(): Promise<void> {
		const last = await conversations.lastChat(mainKey);
		main.transcript.push({
			role: "user",
			content: comingBackNote(last, now()),
			timestamp: now(),
		});
		const model = ai.tutorModel();
		if (model && !main.turn) {
			startTurn(main, model);
		}
	}

	/** Starts the tutor's reply to the transcript as it stands. */
	function startTurn(session: Session, model: TutorModel): void {
		const controller = new AbortController();
		session.turn = controller;
		runTurn(session, model, controller).catch((error) =>
			logProblem("the tutor's turn failed:", error),
		);
	}

	/**
	 * Ends the turn with its final event. The turn is over before the event goes out, so a
	 * listener reacting to it can start the next turn.
	 */
	function settleTurn(
		session: Session,
		event: (id: MessageId) => ConversationEvent,
	): void {
		const reply = currentReply(session);
		session.turn = undefined;
		session.reply = undefined;
		for (const note of session.quiet.splice(0)) {
			session.transcript.push({
				role: "user",
				content: note,
				timestamp: now(),
			});
		}
		// After a card, a reply with nothing in it leaves no empty message behind.
		session.log.publish(
			reply.after &&
				!reply.wrote &&
				event(reply.id).type === "message-completed"
				? { type: "message-dropped", messageId: reply.id, reason: "stopped" }
				: event(reply.id),
		);
	}

	function dropTurn(
		session: Session,
		reason: DropReason,
		detail?: string,
	): void {
		settleTurn(session, (id) => ({
			type: "message-dropped",
			messageId: id,
			reason,
			detail,
		}));
	}

	/** Runs each tool call the model made, and puts the results in the transcript for the next round. */
	async function answerToolCalls(
		transcript: Message[],
		tools: readonly TutorTool[],
		calls: readonly ToolCall[],
	): Promise<void> {
		for (const call of calls) {
			// biome-ignore lint/performance/noAwaitInLoops: tool calls run in the order the model made them; each may show a card or change the library the next one reads.
			const { text, isError } = await runToolCall(tools, call);
			transcript.push({
				role: "toolResult",
				toolCallId: call.id,
				toolName: call.name,
				content: [{ type: "text", text }],
				isError,
				timestamp: now(),
			});
		}
	}

	/** The model's context for a round: the prompt as the library and setup stand now, and the transcript. */
	function contextFor(
		session: Session,
		tools: readonly TutorTool[],
	): ModelContext {
		const prompt =
			session.place.kind === "main" ? tutorSystemPrompt : session.place.prompt;
		return {
			systemPrompt:
				prompt +
				libraryContext(library.library) +
				setupLine(search.setup) +
				deviceLine(session.device) +
				todayLine(now()),
			messages: [...session.transcript],
			tools: tools.map((t) => t.tool),
		};
	}

	/** Plays the rounds of a reply: each streams text and may call tools, whose results go back for another round. Returns why the turn ends early, or nothing once it is complete. */
	async function runRounds(
		session: Session,
		model: TutorModel,
		tools: readonly TutorTool[],
		signal: AbortSignal,
	): Promise<Ended | undefined> {
		for (let round = 0; round < maxToolRounds; round++) {
			// biome-ignore lint/performance/noAwaitInLoops: each round reads the results of the one before it.
			const streamed = await streamRound(
				session,
				model,
				contextFor(session, tools),
				signal,
			);
			if (!("reply" in streamed)) {
				return streamed;
			}
			const { reply } = streamed;
			session.transcript.push({ ...reply, timestamp: now() });
			const calls = reply.content.filter(
				(part): part is ToolCall => part.type === "toolCall",
			);
			if (reply.stopReason !== "toolUse" || calls.length === 0) {
				return undefined;
			}
			await answerToolCalls(session.transcript, tools, calls);
			if (signal.aborted) {
				return { reason: "stopped" };
			}
		}
		return undefined;
	}

	async function runTurn(
		session: Session,
		model: TutorModel,
		controller: AbortController,
	): Promise<void> {
		const first = messageId(newId());
		session.reply = { id: first, wrote: false, after: false };
		session.log.publish({
			type: "message-added",
			message: { id: first, role: "tutor", status: "streaming", parts: [] },
		});
		try {
			const ended = await runRounds(
				session,
				model,
				toolsFor(session),
				controller.signal,
			);
			if (ended) {
				dropTurn(session, ended.reason, ended.detail);
			} else {
				settleTurn(session, (id) => ({
					type: "message-completed",
					messageId: id,
				}));
			}
		} catch (error) {
			if (controller.signal.aborted) {
				dropTurn(session, "stopped");
			} else {
				dropTurn(
					session,
					"failed",
					error instanceof Error ? error.message : String(error),
				);
			}
		}
	}

	/**
	 * Shows a card (a lesson, a visual) in a conversation where the tutor is now. Mid turn, the
	 * reply so far ends above the card and whatever the tutor writes next goes below it.
	 */
	function interject(session: Session, part: Part): void {
		const { log, reply } = session;
		if (reply) {
			log.publish(
				reply.wrote
					? { type: "message-completed", messageId: reply.id }
					: { type: "message-dropped", messageId: reply.id, reason: "stopped" },
			);
		}
		log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "tutor",
				status: "complete",
				parts: [part],
			},
		});
		if (reply) {
			const id = messageId(newId());
			session.reply = { id, wrote: false, after: true };
			log.publish({
				type: "message-added",
				message: { id, role: "tutor", status: "streaming", parts: [] },
			});
		}
	}

	function toolsFor(session: Session): readonly TutorTool[] {
		const { place } = session;
		const visuals = [
			showVisualTool(({ name, title, code: scene }) => {
				interject(session, { kind: "visual", name, title, code: scene });
				return `Shown beside the chat as "${title}". The learner can step through it and use its controls.`;
			}),
			showMapTool(({ ideas, title }) => {
				const mapped = onMap(library.library.units);
				const found = ideas.flatMap((idea) => findUnit(mapped, idea) ?? []);
				const missing = ideas.filter((idea) => !findUnit(mapped, idea));
				if (found.length === 0) {
					return `None of these are on the map: ${missing.join(", ")}.`;
				}
				interject(session, {
					kind: "visual",
					name: "map",
					title,
					map: { focus: [...new Set(found.map((unit) => unit.id))] },
				});
				return `The map is shown as "${title}".${missing.length > 0 ? ` Not on the map, so not shown: ${missing.join(", ")}.` : ""}`;
			}),
			markAnswerTool(({ ask, verdict }) => {
				const parts = session.log.state.messages.flatMap((m) => m.parts);
				if (!parts.some((p) => p.kind === "answer" && p.ask === ask)) {
					return `${ask} is not answered yet; mark an answer after the learner locked it in.`;
				}
				if (parts.some((p) => p.kind === "verdict" && p.ask === ask)) {
					return `${ask} is already marked.`;
				}
				interject(session, { kind: "verdict", ask, verdict });
				return verdict === "spot-on" ? "Marked spot on." : "Marked close.";
			}),
			showPadTool(({ name, title, lines }) => {
				interject(session, { kind: "visual", name, title, pad: { lines } });
				return `Shown beside the chat as "${title}". Reply when they press Send.`;
			}),
			...(code.runner.availability.available
				? [
						showWorkspaceTool(({ name, title, ...workspace }) => {
							interject(session, { kind: "visual", name, title, workspace });
							return `Shown beside the chat as "${title}". You will see each run; reply when they press Check.`;
						}),
						runCodeTool(
							async ({ language, image, files, command, seconds }) => {
								const ran = await code.runner.run({
									image,
									files,
									command,
									...(seconds ? { limits: { seconds } } : {}),
								});
								const result: CodeResult = ran.ok
									? { ok: true, ...ran.outcome }
									: ran;
								interject(session, {
									kind: "tutor-code",
									language,
									files,
									command,
									result,
								});
								return ownRunText(result);
							},
						),
					]
				: []),
			closeVisualTool((name) => {
				if (
					!session.log.state.messages.some((m) =>
						m.parts.some((p) => p.kind === "visual" && p.name === name),
					)
				) {
					return `There is no visual called ${name}.`;
				}
				interject(session, { kind: "visual-closed", name });
				return "Closed.";
			}),
		];
		const quoting = quoteTool(
			async (from, quote) => {
				const page = session.pages.get(from.trim());
				if (page) {
					return quotes(page.text, quote)
						? { kind: "web", url: page.url, site: page.site, title: page.title }
						: undefined;
				}
				const found = await library.findQuote(from, quote);
				return found && { kind: "material", ...found };
			},
			(part) => interject(session, part),
		);
		const always = [
			noteKnowledgeTool(library),
			rememberTool(library),
			...visuals,
			readMaterialTool(library),
			...sourceTools(sources, session.pages),
			quoting,
		];
		if (place.kind === "main") {
			return [
				...always,
				editMapTool(library),
				startLessonTool((plan) => startLesson(session, plan)),
				...teachingTools(
					(change) => proposeTeaching(session, change),
					(answer) => answerTeaching(session, answer),
				),
			];
		}
		return [
			...always,
			finishLessonTool((result) => finishLesson(place.lesson, result)),
		];
	}

	/** Shows a proposed teaching change in the chat; it waits there for the learner's answer. */
	function proposeTeaching(
		session: Session,
		change: { readonly rule: string; readonly why: string },
	): string {
		const proposal = library.proposeTeaching(change);
		interject(session, { kind: "teaching", change: proposal.id });
		return "Shown as a card. Ask them in one short line whether you should; it changes nothing until they answer.";
	}

	/** Settles the proposal, but only once the learner replied to it: a change to the teaching is theirs to approve. */
	function answerTeaching(
		session: Session,
		answer: { readonly answer: "adopt" | "decline"; readonly rule?: string },
	): string {
		const waiting = library.library.teaching.find(
			(t) => t.status.kind === "proposed",
		);
		if (!waiting) {
			return "No teaching change is waiting for an answer.";
		}
		const { messages } = session.log.state;
		const card = messages.findIndex((m) =>
			m.parts.some((p) => p.kind === "teaching" && p.change === waiting.id),
		);
		if (
			card < 0 ||
			!messages.slice(card + 1).some((m) => m.role === "learner")
		) {
			return "Not settled: the learner has not answered it yet. Wait for their reply.";
		}
		library.answerTeaching(
			waiting.id,
			answer.answer === "adopt"
				? { adopt: true, rule: answer.rule }
				: { adopt: false },
		);
		return answer.answer === "adopt"
			? `Adopted. From now on: ${answer.rule?.trim() || waiting.rule}`
			: "Declined. It will not come up again.";
	}

	/** Opens a lesson the main tutor started: its own conversation, briefed from the gap, with a first turn of its own. */
	async function startLesson(
		from: Session,
		plan: Parameters<MaterialLibrary["startLesson"]>[0],
	): Promise<string> {
		const model = ai.tutorModel();
		if (!model) {
			return "No model is connected, so the lesson could not open.";
		}
		const open = library.library.lessons.find((l) => l.status.kind === "open");
		if (open) {
			return `The lesson "${open.title}" is still open. It has to finish or stop first.`;
		}
		const lesson = library.startLesson(plan);
		const { session } = await openLessonSession(lesson);
		session.transcript.push({
			role: "user",
			content: "(I opened the lesson.)",
			timestamp: now(),
		});
		interject(from, { kind: "lesson", lesson: lesson.id });
		startTurn(session, model);
		return "The lesson is open and the learner is there now. Write nothing more.";
	}

	/** A lesson's session: the saved one when it has been running before, so it carries on where it was. */
	async function openLessonSession(
		lesson: Lesson,
	): Promise<{ readonly session: Session; readonly restored: boolean }> {
		const brief = await library.sourceText(lesson.idea, lessonSourceBudget);
		const saved = await conversations.load(lesson.conversation);
		const session = newSession(
			lesson.conversation,
			lesson.conversation,
			{
				kind: "lesson",
				lesson: lesson.id,
				prompt: lessonSystemPrompt(lessonBrief(library.library, lesson, brief)),
			},
			saved,
		);
		sessions.set(lesson.conversation, session);
		return { session, restored: saved !== undefined };
	}

	function finishLesson(
		id: LessonId,
		{
			learned,
			summary,
			noticed,
		}: {
			readonly learned: readonly string[];
			readonly summary: string;
			readonly noticed?: string;
		},
	): string {
		const lesson = library.library.lessons.find((l) => l.id === id);
		if (lesson?.status.kind !== "open") {
			return "This lesson is not open any more.";
		}
		const units = learned.flatMap(
			(title) => findUnit(library.library.units, title) ?? [],
		);
		const unknown = learned.filter(
			(title) => !findUnit(library.library.units, title),
		);
		for (const unit of units) {
			if (library.library.knowledge[unit.id]?.state !== "knows") {
				library.noteKnowledge({
					idea: unit.title,
					state: "knows",
					evidence: `Learned in the lesson "${lesson.title}": ${summary.trim()}`,
				});
			}
		}
		library.setLessonStatus(id, {
			kind: "finished",
			learned: [...new Set(units.map((u) => u.id))],
			summary: summary.trim(),
			...(noticed?.trim() ? { noticed: noticed.trim() } : {}),
		});
		tellMain(
			`(I finished the lesson "${lesson.title}". What I can do now: ${summary.trim()} The app is showing me the map.)`,
		);
		return unknown.length > 0
			? `Finished. These are not on the map, so they did not light up: ${unknown.join(", ")}. Write nothing more.`
			: "Finished. The app shows the map now. Write nothing more.";
	}

	/** Tells the main tutor what happened elsewhere, and lets it reply when it is free. */
	function tellMain(note: string): void {
		main.transcript.push({ role: "user", content: note, timestamp: now() });
		const model = ai.tutorModel();
		if (model && !main.turn) {
			startTurn(main, model);
		}
	}

	function stopLesson(lesson: Lesson): CommandResult {
		if (lesson.status.kind !== "open") {
			return refuse("lesson-not-open", "that lesson is not open");
		}
		sessions.get(lesson.conversation)?.turn?.abort();
		library.setLessonStatus(lesson.id, { kind: "stopped", at: now() });
		tellMain(
			`(I stopped the lesson "${lesson.title}" halfway. What I learned so far is noted.)`,
		);
		return { ok: true };
	}

	async function resumeLesson(lesson: Lesson): Promise<CommandResult> {
		if (lesson.status.kind !== "stopped") {
			return refuse("lesson-not-stopped", "that lesson is not stopped");
		}
		const open = library.library.lessons.find((l) => l.status.kind === "open");
		if (open) {
			return refuse("busy", `the lesson "${open.title}" is still open`);
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		// After a restart the lesson opens from what was saved; without that, from its brief alone.
		const existing = sessions.get(lesson.conversation);
		const { session, restored } = existing
			? { session: existing, restored: true }
			: await openLessonSession(lesson);
		session.transcript.push({
			role: "user",
			content: cameBackNote(restored, since(lesson.status.at, now())),
			timestamp: now(),
		});
		library.setLessonStatus(lesson.id, { kind: "open" });
		startTurn(session, model);
		return { ok: true };
	}

	function lessonCommand(
		command: CommandOf<"stop-lesson" | "resume-lesson">,
	): CommandResult | Promise<CommandResult> {
		const lesson = library.library.lessons.find((l) => l.id === command.lesson);
		if (!lesson) {
			return refuse("unknown-lesson", `no lesson "${command.lesson}"`);
		}
		return command.type === "stop-lesson"
			? stopLesson(lesson)
			: resumeLesson(lesson);
	}

	/** A message the learner wrote, and what the tutor reads of it. */
	function learnerSays(
		session: Session,
		parts: Part[],
		content: UserContent,
	): void {
		session.log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "learner",
				status: "complete",
				parts,
			},
		});
		session.transcript.push({ role: "user", content, timestamp: now() });
	}

	function reportVisual(
		session: Session,
		command: CommandOf<"report-visual">,
	): CommandResult {
		if (!shownVisual(session.log.state, command.name)) {
			return refuse("invalid-command", `no visual called "${command.name}"`);
		}
		const again = session.brokenVisuals.has(command.name);
		session.brokenVisuals.add(command.name);
		session.transcript.push({
			role: "user",
			content: `(The visual "${command.name}" could not be drawn: ${command.problem}${again ? " It failed again; explain it in words instead." : " Fix it, or explain in words."})`,
			timestamp: now(),
		});
		const model = ai.tutorModel();
		if (model && !session.turn && !again) {
			startTurn(session, model);
		}
		return { ok: true };
	}

	function sayText(session: Session, command: CommandOf<"say">): CommandResult {
		if (session.turn) {
			return stillReplying();
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		learnerSays(session, [{ kind: "text", text: command.text }], command.text);
		startTurn(session, model);
		return { ok: true };
	}

	function answerAsk(
		session: Session,
		command: CommandOf<"answer">,
	): CommandResult {
		// Words they are saying right now go along with the answer, like a lock they say.
		const live = session.hearing?.sums.listening;
		const spoken = live?.words.trim()
			? withQueued(session.log.state.queued, withoutLock(live.words), live.sums)
			: session.log.state.queued;
		const result = lockAnswer(
			session,
			command.ask,
			command.dontKnow ? undefined : command.text,
			spoken,
		);
		if (result.ok && live) {
			endHearing(session);
		}
		return result;
	}

	function sendQueued(session: Session): CommandResult {
		const { queued } = session.log.state;
		if (!queued) {
			return refuse("nothing-queued", "no spoken words are waiting");
		}
		if (session.turn) {
			return stillReplying();
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		session.log.publish({ type: "words-queued" });
		sendSpoken(session, model, queued);
		return { ok: true };
	}

	function dropQueued(session: Session): CommandResult {
		if (session.log.state.queued) {
			session.log.publish({ type: "words-queued" });
		}
		return { ok: true };
	}

	function draftAnswer(
		session: Session,
		command: CommandOf<"draft-answer">,
	): CommandResult {
		const asked = asks(session.log.state).find((a) => a.id === command.ask);
		if (!asked) {
			return refuse(
				"unknown-ask",
				`the tutor asked nothing called "${command.ask}"`,
			);
		}
		if (asked.answered) {
			return refuse("already-answered", "that question is already answered");
		}
		session.log.publish({
			type: "answer-drafted",
			ask: command.ask,
			...(command.text ? { draft: { text: command.text } } : {}),
		});
		return { ok: true };
	}

	function hearWords(
		session: Session,
		command: CommandOf<"hear">,
	): CommandResult {
		if (session.ended && command.words !== "") {
			return { ok: true };
		}
		session.ended = false;
		// Works while the tutor replies too: the learner may think aloud before the reply ends.
		const hearing = session.hearing ?? {
			sums: eagerSums({
				models: () => ai.backgroundModels(),
				onChange: () => {
					publishListening(session);
					session.hearing?.answer?.sumsChanged();
				},
			}),
		};
		session.hearing = hearing;
		// A said lock is final, as if Lock in was tapped: what follows it is not part of the turn.
		if (hearing.locking) {
			return { ok: true };
		}
		followOpenAsk(session, hearing);
		hearing.answer?.hear(command.words);
		hearing.sums.hear(command.words);
		publishListening(session);
		if (hearing.answer && saysLock(command.words)) {
			lockByVoice(session, hearing, hearing.answer).catch((error) =>
				logProblem("could not lock the answer by voice:", error),
			);
		}
		return { ok: true };
	}

	async function stopListening(
		session: Session,
		command: CommandOf<"stop-hearing">,
	): Promise<CommandResult> {
		session.ended = false;
		const { hearing } = session;
		if (!(command.send && hearing?.sums.listening.words.trim())) {
			// Dropped, or sent with nothing heard: there is no message to make; the card's draft and the queue stay as they were.
			stopHearing(session);
			return { ok: true };
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		// The card's draft needs the draft for the last words said, though not at any cost.
		if (hearing.answer) {
			await within(hearing.answer.settled(), draftWait);
		}
		// A lock may have ended the turn meanwhile.
		if (session.hearing !== hearing) {
			return { ok: true };
		}
		const heard = hearing.sums.listening;
		const answer = hearing.answer?.answer;
		stopHearing(session);
		// An answer heard on the open card fills the card's draft, and so does a said "I don't know".
		const draft = answer && heardDraft(answer);
		if (answer && draft) {
			session.log.publish({ type: "answer-drafted", ask: answer.ask, draft });
		}
		queueOrSend(
			session,
			model,
			withQueued(session.log.state.queued, heard.words.trim(), heard.sums),
		);
		return { ok: true };
	}

	/** The words wait when something else could take them (an open card) or the tutor still replies; else they go. */
	function queueOrSend(
		session: Session,
		model: TutorModel,
		spoken: QueuedWords,
	): void {
		if (openAsk(session.log.state) || session.turn) {
			session.log.publish({ type: "words-queued", queued: spoken });
			return;
		}
		if (session.log.state.queued) {
			session.log.publish({ type: "words-queued" });
		}
		sendSpoken(session, model, spoken);
	}

	function converse(
		command: Extract<Command, { conversationId: ConversationId }>,
		device: Device,
	): CommandResult | Promise<CommandResult> {
		const session = sessions.get(command.conversationId);
		if (!session) {
			return refuse(
				"unknown-conversation",
				`no conversation "${command.conversationId}"`,
			);
		}
		session.device = device;
		switch (command.type) {
			case "say":
				return sayText(session, command);
			case "answer":
				return answerAsk(session, command);
			case "send-queued":
				return sendQueued(session);
			case "drop-queued":
				return dropQueued(session);
			case "draft-answer":
				return draftAnswer(session, command);
			case "hear":
				return hearWords(session, command);
			case "stop-hearing":
				return stopListening(session, command);
			case "stop":
				session.turn?.abort();
				return { ok: true };
			case "run-code":
				return runCode(session, command);
			case "send-pad":
				return sendPad(session, command);
			case "report-visual":
				return reportVisual(session, command);
		}
	}

	/**
	 * Starts a run of the learner's files in a workspace and answers at once: the run shows as
	 * `running` until its result lands as a message. The tutor reads along with a run; a check
	 * also asks it to reply.
	 */
	function runCode(
		session: Session,
		command: CommandOf<"run-code">,
	): CommandResult {
		const plan = planRun(
			session.log.state,
			command,
			code.runner.availability,
			session.turn !== undefined,
		);
		if ("error" in plan) {
			return plan;
		}
		const { workspace, check } = plan;
		const files = { ...workspace.files, ...command.files };
		session.log.publish({
			type: "running",
			running: { workspace: command.workspace, mode: command.mode },
		});
		code.runner
			.run({
				image: workspace.image,
				files: { ...files, ...check?.files },
				command: check?.command ?? workspace.run,
			})
			.then(
				(ran): CodeResult => (ran.ok ? { ok: true, ...ran.outcome } : ran),
				// A run that broke shows as a failed run, so the learner is not left waiting.
				(error): CodeResult => ({
					ok: false,
					error: error instanceof Error ? error.message : String(error),
				}),
			)
			.then((result) => {
				session.log.publish({ type: "running" });
				ranCode(session, command, files, result);
			})
			.catch((error) => logProblem("could not show the run:", error));
		return { ok: true };
	}

	/** A run's result: a message for every screen, and a note the tutor reads along with or, for a check, replies to. */
	function ranCode(
		session: Session,
		command: Extract<Command, { type: "run-code" }>,
		files: Readonly<Record<string, string>>,
		result: CodeResult,
	): void {
		session.log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "learner",
				status: "complete",
				parts: [
					{
						kind: "code-run",
						workspace: command.workspace,
						mode: command.mode,
						files,
						result,
					},
				],
			},
		});

		const note = codeRunNote(command.workspace, command.mode, files, result);
		const model = ai.tutorModel();
		// A run is read along with; so is a check that finds the tutor already replying, which it sees when that reply ends.
		if (session.turn) {
			session.quiet.push(note);
		} else {
			session.transcript.push({
				role: "user",
				content: note,
				timestamp: now(),
			});
		}
		if (command.mode === "check" && model && !session.turn) {
			startTurn(session, model);
		}
	}

	/**
	 * The learner's pad, as it is now, becomes their message, and the tutor replies to it. The
	 * tutor reads what changed since the last send from this showing, and gets a picture only when
	 * the handwriting changed and its model can see pictures; otherwise it is told the handwriting
	 * changed.
	 */
	function sendPad(
		session: Session,
		command: CommandOf<"send-pad">,
	): CommandResult {
		const read = readPad(
			session.log.state,
			command,
			ai.setup.ai.model?.seesImages === true,
		);
		if ("error" in read) {
			return read;
		}
		const { lines, hand, change, picture } = read;
		if (session.turn) {
			return stillReplying();
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		const note = padNote(
			command.pad,
			lines,
			handwritingSeen(hand, picture),
			change,
		);
		// The tutor keeps only the newest picture of the pad, and none once the handwriting is wiped.
		if (change.drawing) {
			forgetPadPictures(session.transcript, command.pad);
		}
		learnerSays(
			session,
			[padPart(command.pad, lines, hand)],
			padContent(note, picture),
		);
		startTurn(session, model);
		return { ok: true };
	}

	/** Sends spoken words as the learner's message: the tutor reads them as heard, the bubble later shows them tidied. */
	function sendSpoken(
		session: Session,
		model: TutorModel,
		{ words, sums }: QueuedWords,
	): void {
		const parts: Part[] =
			sums.length > 0
				? [
						{ kind: "text", text: words },
						{ kind: "sums", sums },
					]
				: [{ kind: "text", text: words }];
		const id = messageId(newId());
		session.log.publish({
			type: "message-added",
			message: { id, role: "learner", status: "complete", parts },
		});
		session.transcript.push({
			role: "user",
			content: spokenNote(words, sums),
			timestamp: now(),
		});
		startTurn(session, model);
		tidy(session, id, words);
	}

	/** Tidies the spoken words of message `id` for the learner's bubble, in the background. */
	function tidy(session: Session, id: MessageId, words: string): void {
		tidyWords(ai.backgroundModels(), words)
			.then((tidied) => {
				if (tidied && tidied !== words) {
					session.log.publish({
						type: "text-tidied",
						messageId: id,
						text: tidied,
					});
				}
			})
			.catch((error) => logProblem("could not tidy the spoken words:", error));
	}

	/** Shows what is heard now, when it changed. */
	function publishListening(session: Session): void {
		const { hearing } = session;
		if (!hearing) {
			return;
		}
		const answer = hearing.answer && {
			...hearing.answer.answer,
			...(hearing.locking ? { locking: true as const } : {}),
		};
		const listening: Listening = {
			...hearing.sums.listening,
			...(answer ? { answer } : {}),
		};
		if (
			JSON.stringify(listening) !== JSON.stringify(session.log.state.listening)
		) {
			session.log.publish({ type: "listening", listening });
		}
	}

	/** Keeps the live draft on the newest card that takes an answer, which can arrive while the learner talks. */
	function followOpenAsk(session: Session, hearing: Hearing): void {
		const ask = openAsk(session.log.state);
		if (ask?.id === hearing.answer?.answer.ask) {
			return;
		}
		hearing.answer?.stop();
		hearing.answer =
			ask &&
			eagerAnswer({
				ask,
				draft: session.log.state.answerDrafts?.[ask.id]?.text,
				models: () => ai.backgroundModels(),
				sums: hearing.sums,
				onChange: () => publishListening(session),
			});
	}

	/**
	 * "Lock it in": final once said, like tapping Lock in. Locks what the card holds once the draft
	 * caught up with the words up to the phrase (a heard "I don't know", the heard draft, or else
	 * what was typed) and ends the turn. With nothing to lock, or while the tutor replies, listening goes on.
	 */
	async function lockByVoice(
		session: Session,
		hearing: Hearing,
		answer: EagerAnswer,
	): Promise<void> {
		if (hearing.locking) {
			return;
		}
		hearing.locking = true;
		publishListening(session);
		// The draft may lag the words by a call or two; a lock that waits longer feels broken.
		const caught = await within(answer.settled(), draftWait);
		if (!caught) {
			journal.record({
				kind: "decision",
				conversation: session.log.state.id,
				what: `a said lock stopped waiting for the sums and the draft after ${draftWait} ms`,
			});
		}
		hearing.locking = false;
		if (session.hearing !== hearing || hearing.answer !== answer) {
			return;
		}
		const heard = hearing.sums.listening;
		const { ask } = answer.answer;
		const saved = session.log.state.answerDrafts?.[ask];
		const { dontKnow, text } = cardHolds(answer.answer, saved);
		// A heard "I don't know" locks like the button; otherwise what the card holds.
		const given = dontKnow ? undefined : text?.trim();
		if (
			!(
				(dontKnow || given) &&
				lockAnswer(
					session,
					ask,
					given,
					withQueued(
						session.log.state.queued,
						withoutLock(heard.words),
						heard.sums,
					),
				).ok
			)
		) {
			// Nothing to lock (or the tutor is still replying): they keep talking.
			journal.record({
				kind: "decision",
				conversation: session.log.state.id,
				what: "a said lock did not lock",
				details: {
					heard: heard.words,
					sums: heard.sums,
					answer: answer.answer,
					saved,
					replying: session.turn !== undefined,
				},
			});
			publishListening(session);
			return;
		}
		endHearing(session);
	}

	/** The engine ends the spoken turn itself; what the recognizer still sends for it is not taken. */
	function endHearing(session: Session): void {
		stopHearing(session);
		session.ended = true;
	}

	/**
	 * Locks the learner's answer to `ask`: once, only for a question that was asked. No text is
	 * "I don't know". What they said out loud while answering goes along for the tutor.
	 */
	function lockAnswer(
		session: Session,
		ask: string,
		given: string | undefined,
		spoken: QueuedWords | undefined,
	): CommandResult {
		const lock = lockable(session, ask, given);
		if ("error" in lock) {
			return lock;
		}
		const { model, text } = lock;
		if (session.log.state.answerDrafts?.[ask]) {
			session.log.publish({ type: "answer-drafted", ask });
		}
		if (session.log.state.queued) {
			session.log.publish({ type: "words-queued" });
		}
		const { said, parts, note } = lockedAnswer(ask, given, text, spoken);
		const id = messageId(newId());
		session.log.publish({
			type: "message-added",
			message: { id, role: "learner", status: "complete", parts },
		});
		if (said) {
			tidy(session, id, said);
		}
		session.transcript.push({ role: "user", content: note, timestamp: now() });
		startTurn(session, model);
		return { ok: true };
	}

	/** Why `given` cannot lock `ask` now; otherwise the model that replies to it and the answer's text. */
	function lockable(
		session: Session,
		ask: string,
		given: string | undefined,
	): Refusal | { readonly model: TutorModel; readonly text: string } {
		if (session.turn) {
			return stillReplying();
		}
		const asked = asks(session.log.state).find((a) => a.id === ask);
		if (!asked) {
			return refuse("unknown-ask", `the tutor asked nothing called "${ask}"`);
		}
		// The app owns the lock: an answer, once given, stays.
		if (asked.answered) {
			return refuse("already-answered", "that question is already answered");
		}
		const text = given?.trim() ?? "";
		if (given !== undefined && !text) {
			return refuse("invalid-command", "an answer needs text, or dontKnow");
		}
		const model = ai.tutorModel();
		if (!model) {
			return noModelConnected();
		}
		return { model, text };
	}

	function stopHearing(session: Session): void {
		session.hearing?.sums.stop();
		session.hearing?.answer?.stop();
		session.hearing = undefined;
		if (session.log.state.listening) {
			session.log.publish({ type: "listening" });
		}
	}

	async function addMaterial(
		id: ConversationId,
		file: IncomingFile,
	): Promise<AddMaterialResult> {
		const session = sessions.get(id);
		if (!session) {
			return refuse("unknown-conversation", `no conversation "${id}"`);
		}
		let material: Awaited<ReturnType<MaterialLibrary["add"]>>;
		try {
			material = await library.add(file);
		} catch (error) {
			if (error instanceof MaterialProblem) {
				return {
					ok: false,
					error: { code: "unreadable-material", message: error.message },
				};
			}
			throw error;
		}
		const { log, transcript } = session;
		log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "learner",
				status: "complete",
				parts: [
					{ kind: "material", material: material.id, name: material.name },
				],
			},
		});
		log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "tutor",
				status: "complete",
				parts: [{ kind: "reading", material: material.id }],
			},
		});
		transcript.push({
			role: "user",
			content: `(I added "${material.name}", ${material.extent}. The app reads it in the background and shows the reading.)`,
			timestamp: now(),
		});
		const model = ai.tutorModel();
		if (model && !session.turn) {
			startTurn(session, model);
		}
		return { ok: true, material: material.id };
	}

	async function execute(
		command: Command,
		device: Device = "mac",
	): Promise<CommandResult> {
		if ("conversationId" in command) {
			// Only conversation commands are journaled: others can carry keys and passwords.
			const started = performance.now();
			const ms = () => Math.round(performance.now() - started);
			try {
				const result = await converse(command, device);
				journal.record({ kind: "command", device, command, ms: ms(), result });
				return result;
			} catch (error) {
				journal.record({ kind: "command", device, command, ms: ms(), error });
				throw error;
			}
		}
		switch (command.type) {
			case "retry-reading":
			case "remove-material":
				return library.execute(command);
			case "stop-lesson":
			case "resume-lesson":
				return lessonCommand(command);
			case "undo-teaching":
				return library.undoTeaching(command.change)
					? { ok: true }
					: refuse(
							"unknown-teaching",
							`no adopted teaching change "${command.change}"`,
						);
			case "forget-fact":
				return library.forget(command.fact)
					? { ok: true }
					: refuse("unknown-fact", `no fact "${command.fact}"`);
			case "choose-search":
			case "set-search-key":
			case "forget-search-key":
				return search.execute(command);
			case "turn-on-code":
			case "turn-off-code":
			case "clear-code-languages":
				return code.execute(command);
			default:
				return ai.execute(command);
		}
	}

	return {
		execute,
		addMaterial,
		get library() {
			return library.library;
		},
		subscribeLibrary: (listener) => library.subscribe(listener),
		subscribeChats(listener) {
			if (pastChats) {
				listener(pastChats);
			}
			chatListeners.add(listener);
			return () => chatListeners.delete(listener);
		},
		async pastChat(id) {
			if (!isChatKey(id) || id === mainKey) {
				return;
			}
			return (await conversations.load(id))?.conversation;
		},
		conversation: (id) => sessions.get(id)?.log.state,
		subscribe: (id, listener) => sessions.get(id)?.log.subscribe(listener),
		get setup() {
			return { ...ai.setup, search: search.setup, code: code.setup };
		},
		subscribeSetup(listener) {
			// Every part calls back right away on subscribing; the listener hears the whole setup once all are in.
			let subscribed = false;
			const send = () => {
				// biome-ignore lint/suspicious/noUnnecessaryConditions: `subscribed` turns true below, once every part has called back.
				if (subscribed) {
					listener({ ...ai.setup, search: search.setup, code: code.setup });
				}
			};
			const stops = [
				ai.subscribe(send),
				search.subscribe(send),
				code.subscribe(send),
			];
			subscribed = true;
			send();
			return () => {
				for (const stop of stops) {
					stop();
				}
			};
		},
	};
}
