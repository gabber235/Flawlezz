import {
	conversationId,
	mainConversation,
	messageText,
	messageId,
	onMap,
	lastPadSend,
	padChange,
	type ChatSummary,
	type Command,
	type Device,
	type CommandResult,
	type Conversation,
	type ConversationEvent,
	type ConversationId,
	type DropReason,
	type QueuedWords,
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
import { openSources, quotes, type OpenSources, type Page } from "./sources.ts";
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
}

export type SetupListener = (setup: Setup) => void;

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

export interface Engine {
	/** Runs a command from `device` (the Mac when left out). A `say` returns once the reply has started; watch the conversation for the rest. */
	execute(command: Command, device?: Device): Promise<CommandResult>;
	conversation(id: ConversationId): Conversation | undefined;
	/** Sends a snapshot, then every event. Returns the unsubscribe function, or undefined for an unknown conversation. */
	subscribe(
		id: ConversationId,
		listener: ConversationListener,
	): (() => void) | undefined;
	readonly setup: Setup;
	/** Sends the current setup, then every change. Returns the unsubscribe function. */
	subscribeSetup(listener: SetupListener): () => void;
	/**
	 * Takes material the learner added in a conversation: it shows there with a live reading
	 * card, reading starts in the background, and the tutor replies while it reads.
	 */
	addMaterial(
		id: ConversationId,
		file: IncomingFile,
	): Promise<AddMaterialResult>;
	readonly library: Library;
	/** Sends the current library, then every change. Returns the unsubscribe function. */
	subscribeLibrary(listener: LibraryListener): () => void;
	/** Sends the main chats from earlier openings, newest first, once they are read. Returns the unsubscribe function. */
	subscribeChats(listener: (chats: readonly ChatSummary[]) => void): () => void;
	/** An earlier main chat as it was saved, read only; undefined when there is none by that id. */
	pastChat(id: ConversationId): Promise<Conversation | undefined>;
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
		let saving = Promise.resolve();
		session.log.subscribe((event) => {
			// Streaming text and what is heard change many times a second; neither is worth a save on its own.
			if (
				event.type === "snapshot" ||
				event.type === "text-appended" ||
				event.type === "listening" ||
				event.type === "running"
			)
				return;
			const { listening: _, running: __, ...conversation } = session.log.state;
			const snapshot = { conversation, transcript: [...session.transcript] };
			saving = saving
				.then(() => conversations.save(key, snapshot))
				.catch((error) => console.error(`could not save ${key}:`, error));
		});
		return session;
	};
	const main = newSession(mainConversation, mainKey, { kind: "main" });

	// Earlier main chats, read once: today's chat joins them the next time the app opens.
	let pastChats: readonly ChatSummary[] | undefined;
	const chatListeners = new Set<(chats: readonly ChatSummary[]) => void>();
	void (async () => {
		const summaries: ChatSummary[] = [];
		for (const key of await conversations.chatKeys()) {
			const saved = key === mainKey ? undefined : await conversations.load(key);
			const summary = saved && summarizeChat(key, saved.conversation);
			if (summary) summaries.unshift(summary);
		}
		pastChats = summaries;
		for (const listener of chatListeners) listener(summaries);
	})().catch((error) =>
		console.error("could not list the earlier chats:", error),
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
		)
			return;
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
		void welcomeBack();
	});

	async function welcomeBack(): Promise<void> {
		const last = await conversations.lastChat(mainKey);
		main.transcript.push({
			role: "user",
			content: comingBackNote(last, now()),
			timestamp: now(),
		});
		const model = ai.tutorModel();
		if (model && !main.turn) startTurn(main, model);
	}

	/** Starts the tutor's reply to the transcript as it stands. */
	function startTurn(session: Session, model: TutorModel): void {
		const controller = new AbortController();
		session.turn = controller;
		void runTurn(session, model, controller);
	}

	async function runTurn(
		session: Session,
		model: TutorModel,
		controller: AbortController,
	): Promise<void> {
		const { log, transcript } = session;
		const first = messageId(newId());
		session.reply = { id: first, wrote: false, after: false };
		log.publish({
			type: "message-added",
			message: { id: first, role: "tutor", status: "streaming", parts: [] },
		});
		// The turn ends before its final event goes out, so a listener reacting to that event can start the next turn.
		const settle = (event: (id: MessageId) => ConversationEvent) => {
			const reply = session.reply!;
			session.turn = undefined;
			session.reply = undefined;
			for (const note of session.quiet.splice(0))
				transcript.push({ role: "user", content: note, timestamp: now() });
			// After a card, a reply with nothing in it leaves no empty message behind.
			log.publish(
				reply.after &&
					!reply.wrote &&
					event(reply.id).type === "message-completed"
					? { type: "message-dropped", messageId: reply.id, reason: "stopped" }
					: event(reply.id),
			);
		};
		const drop = (reason: DropReason, detail?: string) =>
			settle((messageId) => ({
				type: "message-dropped",
				messageId,
				reason,
				detail,
			}));
		const tools = toolsFor(session);

		try {
			// Each round streams text and may call tools; their results go back for another round, all in one reply.
			for (let round = 0; round < maxToolRounds; round++) {
				let reply: AssistantMessage | undefined;
				let separated = !session.reply!.wrote;
				const prompt =
					session.place.kind === "main"
						? tutorSystemPrompt
						: session.place.prompt;
				const context = {
					systemPrompt:
						prompt +
						libraryContext(library.library) +
						setupLine(search.setup) +
						deviceLine(session.device) +
						todayLine(now()),
					messages: [...transcript],
					tools: tools.map((t) => t.tool),
				};
				for await (const event of model(context, controller.signal)) {
					if (event.type === "text_delta" && event.delta) {
						const current = session.reply!;
						// Text after a tool round starts a new paragraph.
						if (!separated) {
							log.publish({
								type: "text-appended",
								messageId: current.id,
								text: "\n\n",
							});
							separated = true;
						}
						log.publish({
							type: "text-appended",
							messageId: current.id,
							text: event.delta,
						});
						current.wrote = true;
					} else if (event.type === "done") {
						reply = event.message;
					} else if (event.type === "error") {
						return controller.signal.aborted || event.reason === "aborted"
							? drop("stopped")
							: drop("failed", event.error.errorMessage);
					}
				}
				if (!reply)
					return drop("failed", "the reply ended before it was finished");
				transcript.push({ ...reply, timestamp: now() });
				const calls = reply.content.filter(
					(part): part is ToolCall => part.type === "toolCall",
				);
				if (reply.stopReason !== "toolUse" || calls.length === 0) break;
				for (const call of calls) {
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
				if (controller.signal.aborted) return drop("stopped");
			}
			settle((messageId) => ({ type: "message-completed", messageId }));
		} catch (error) {
			if (controller.signal.aborted) drop("stopped");
			else
				drop("failed", error instanceof Error ? error.message : String(error));
		}
	}

	/**
	 * Shows a card (a lesson, a visual) in a conversation where the tutor is now. Mid turn, the
	 * reply so far ends above the card and whatever the tutor writes next goes below it.
	 */
	function interject(session: Session, part: Part): void {
		const { log } = session;
		const reply = session.reply;
		if (reply)
			log.publish(
				reply.wrote
					? { type: "message-completed", messageId: reply.id }
					: { type: "message-dropped", messageId: reply.id, reason: "stopped" },
			);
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
		const place = session.place;
		const visuals = [
			showVisualTool(({ name, title, code }) => {
				interject(session, { kind: "visual", name, title, code });
				return `Shown beside the chat as "${title}". The learner can step through it and use its controls.`;
			}),
			showMapTool(({ ideas, title }) => {
				const mapped = onMap(library.library.units);
				const found = ideas.flatMap((idea) => findUnit(mapped, idea) ?? []);
				const missing = ideas.filter((idea) => !findUnit(mapped, idea));
				if (found.length === 0)
					return `None of these are on the map: ${missing.join(", ")}.`;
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
				if (!parts.some((p) => p.kind === "answer" && p.ask === ask))
					return `${ask} is not answered yet; mark an answer after the learner locked it in.`;
				if (parts.some((p) => p.kind === "verdict" && p.ask === ask))
					return `${ask} is already marked.`;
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
				)
					return `There is no visual called ${name}.`;
				interject(session, { kind: "visual-closed", name });
				return "Closed.";
			}),
		];
		const quoting = quoteTool(
			async (from, quote) => {
				const page = session.pages.get(from.trim());
				if (page)
					return quotes(page.text, quote)
						? { kind: "web", url: page.url, site: page.site, title: page.title }
						: undefined;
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
		if (place.kind === "main")
			return [
				...always,
				editMapTool(library),
				startLessonTool((plan) => startLesson(session, plan)),
				...teachingTools(
					(change) => proposeTeaching(session, change),
					(answer) => answerTeaching(session, answer),
				),
			];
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
		if (!waiting) return "No teaching change is waiting for an answer.";
		const messages = session.log.state.messages;
		const card = messages.findIndex((m) =>
			m.parts.some((p) => p.kind === "teaching" && p.change === waiting.id),
		);
		if (card < 0 || !messages.slice(card + 1).some((m) => m.role === "learner"))
			return "Not settled: the learner has not answered it yet. Wait for their reply.";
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
		if (!model) return "No model is connected, so the lesson could not open.";
		const open = library.library.lessons.find((l) => l.status.kind === "open");
		if (open)
			return `The lesson "${open.title}" is still open. It has to finish or stop first.`;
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
		const sources = await library.sourceText(lesson.idea, lessonSourceBudget);
		const saved = await conversations.load(lesson.conversation);
		const session = newSession(
			lesson.conversation,
			lesson.conversation,
			{
				kind: "lesson",
				lesson: lesson.id,
				prompt: lessonSystemPrompt(
					lessonBrief(library.library, lesson, sources),
				),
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
		if (!lesson || lesson.status.kind !== "open")
			return "This lesson is not open any more.";
		const units = learned.flatMap(
			(title) => findUnit(library.library.units, title) ?? [],
		);
		const unknown = learned.filter(
			(title) => !findUnit(library.library.units, title),
		);
		for (const unit of units) {
			if (library.library.knowledge[unit.id]?.state !== "knows")
				library.noteKnowledge({
					idea: unit.title,
					state: "knows",
					evidence: `Learned in the lesson "${lesson.title}": ${summary.trim()}`,
				});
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
		if (model && !main.turn) startTurn(main, model);
	}

	async function lessonCommand(
		command: Extract<Command, { type: "stop-lesson" | "resume-lesson" }>,
	): Promise<CommandResult> {
		const lesson = library.library.lessons.find((l) => l.id === command.lesson);
		if (!lesson)
			return {
				ok: false,
				error: {
					code: "unknown-lesson",
					message: `no lesson "${command.lesson}"`,
				},
			};
		switch (command.type) {
			case "stop-lesson": {
				if (lesson.status.kind !== "open")
					return {
						ok: false,
						error: {
							code: "lesson-not-open",
							message: "that lesson is not open",
						},
					};
				sessions.get(lesson.conversation)?.turn?.abort();
				library.setLessonStatus(lesson.id, { kind: "stopped", at: now() });
				tellMain(
					`(I stopped the lesson "${lesson.title}" halfway. What I learned so far is noted.)`,
				);
				return { ok: true };
			}
			case "resume-lesson": {
				if (lesson.status.kind !== "stopped")
					return {
						ok: false,
						error: {
							code: "lesson-not-stopped",
							message: "that lesson is not stopped",
						},
					};
				const open = library.library.lessons.find(
					(l) => l.status.kind === "open",
				);
				if (open)
					return {
						ok: false,
						error: {
							code: "busy",
							message: `the lesson "${open.title}" is still open`,
						},
					};
				const model = ai.tutorModel();
				if (!model)
					return {
						ok: false,
						error: {
							code: "not-connected",
							message: "connect an AI model first",
						},
					};
				// After a restart the lesson opens from what was saved; without that, from its brief alone.
				const existing = sessions.get(lesson.conversation);
				const { session, restored } = existing
					? { session: existing, restored: true }
					: await openLessonSession(lesson);
				const away = since(lesson.status.at, now());
				session.transcript.push({
					role: "user",
					content: restored
						? `(I came back to the lesson, ${away} after stopping.${away.includes("day") || away.includes("week") ? " Check briefly what stuck before carrying on, or replan." : ""})`
						: "(I came back to this lesson. What we said in it before is not available, so pick up from what is noted about me.)",
					timestamp: now(),
				});
				library.setLessonStatus(lesson.id, { kind: "open" });
				startTurn(session, model);
				return { ok: true };
			}
		}
	}

	async function converse(
		command: Extract<Command, { conversationId: ConversationId }>,
		device: Device,
	): Promise<CommandResult> {
		const session = sessions.get(command.conversationId);
		if (!session)
			return {
				ok: false,
				error: {
					code: "unknown-conversation",
					message: `no conversation "${command.conversationId}"`,
				},
			};
		session.device = device;
		switch (command.type) {
			case "say": {
				if (session.turn)
					return {
						ok: false,
						error: { code: "busy", message: "the tutor is still replying" },
					};
				const model = ai.tutorModel();
				if (!model)
					return {
						ok: false,
						error: {
							code: "not-connected",
							message: "connect an AI model first",
						},
					};
				session.log.publish({
					type: "message-added",
					message: {
						id: messageId(newId()),
						role: "learner",
						status: "complete",
						parts: [{ kind: "text", text: command.text }],
					},
				});
				session.transcript.push({
					role: "user",
					content: command.text,
					timestamp: now(),
				});
				startTurn(session, model);
				return { ok: true };
			}
			case "answer": {
				// Words they are saying right now go along with the answer, like a lock they say.
				const live = session.hearing?.sums.listening;
				const spoken = live?.words.trim()
					? withQueued(
							session.log.state.queued,
							withoutLock(live.words),
							live.sums,
						)
					: session.log.state.queued;
				const result = lockAnswer(
					session,
					command.ask,
					command.dontKnow ? undefined : command.text,
					spoken,
				);
				if (result.ok && live) endHearing(session);
				return result;
			}
			case "send-queued": {
				const queued = session.log.state.queued;
				if (!queued)
					return {
						ok: false,
						error: {
							code: "nothing-queued",
							message: "no spoken words are waiting",
						},
					};
				if (session.turn)
					return {
						ok: false,
						error: { code: "busy", message: "the tutor is still replying" },
					};
				const model = ai.tutorModel();
				if (!model)
					return {
						ok: false,
						error: {
							code: "not-connected",
							message: "connect an AI model first",
						},
					};
				session.log.publish({ type: "words-queued" });
				sendSpoken(session, model, queued);
				return { ok: true };
			}
			case "drop-queued":
				if (session.log.state.queued)
					session.log.publish({ type: "words-queued" });
				return { ok: true };
			case "draft-answer": {
				const asked = asks(session.log.state).find((a) => a.id === command.ask);
				if (!asked)
					return {
						ok: false,
						error: {
							code: "unknown-ask",
							message: `the tutor asked nothing called "${command.ask}"`,
						},
					};
				if (asked.answered)
					return {
						ok: false,
						error: {
							code: "already-answered",
							message: "that question is already answered",
						},
					};
				session.log.publish({
					type: "answer-drafted",
					ask: command.ask,
					...(command.text ? { draft: { text: command.text } } : {}),
				});
				return { ok: true };
			}
			case "hear": {
				if (session.ended && command.words !== "") return { ok: true };
				session.ended = false;
				// Works while the tutor replies too: the learner may think aloud before the reply ends.
				const hearing = (session.hearing ??= {
					sums: eagerSums({
						models: () => ai.backgroundModels(),
						onChange: () => {
							publishListening(session);
							session.hearing?.answer?.sumsChanged();
						},
					}),
				});
				// A said lock is final, as if Lock in was tapped: what follows it is not part of the turn.
				if (hearing.locking) return { ok: true };
				followOpenAsk(session, hearing);
				hearing.answer?.hear(command.words);
				hearing.sums.hear(command.words);
				publishListening(session);
				if (hearing.answer && saysLock(command.words))
					void lockByVoice(session, hearing, hearing.answer);
				return { ok: true };
			}
			case "stop-hearing": {
				session.ended = false;
				const hearing = session.hearing;
				if (command.send && hearing?.sums.listening.words.trim()) {
					const model = ai.tutorModel();
					if (!model)
						return {
							ok: false,
							error: {
								code: "not-connected",
								message: "connect an AI model first",
							},
						};
					// The card's draft needs the draft for the last words said, though not at any cost.
					if (hearing.answer) await within(hearing.answer.settled(), draftWait);
					// A lock may have ended the turn meanwhile.
					if (session.hearing !== hearing) return { ok: true };
					const heard = hearing.sums.listening;
					const answer = hearing.answer?.answer;
					stopHearing(session);
					// An answer heard on the open card fills the card's draft.
					if (answer?.draft && answer.from !== undefined)
						session.log.publish({
							type: "answer-drafted",
							ask: answer.ask,
							draft: { text: answer.draft },
						});
					const spoken = withQueued(
						session.log.state.queued,
						heard.words.trim(),
						heard.sums,
					);
					// The words wait when something else could take them (an open card) or the tutor still replies; else they go.
					if (openAsk(session.log.state) || session.turn)
						session.log.publish({ type: "words-queued", queued: spoken });
					else {
						if (session.log.state.queued)
							session.log.publish({ type: "words-queued" });
						sendSpoken(session, model, spoken);
					}
					return { ok: true };
				}
				// Dropped, or sent with nothing heard: there is no message to make; the card's draft and the queue stay as they were.
				stopHearing(session);
				return { ok: true };
			}
			case "stop":
				session.turn?.abort();
				return { ok: true };
			case "run-code":
				return runCode(session, command);
			case "send-pad":
				return sendPad(session, command);
			case "report-visual": {
				if (!shownVisual(session.log.state, command.name)) {
					return {
						ok: false,
						error: {
							code: "invalid-command",
							message: `no visual called "${command.name}"`,
						},
					};
				}
				const again = session.brokenVisuals.has(command.name);
				session.brokenVisuals.add(command.name);
				session.transcript.push({
					role: "user",
					content: `(The visual "${command.name}" could not be drawn: ${command.problem}${again ? " It failed again; explain it in words instead." : " Fix it, or explain in words."})`,
					timestamp: now(),
				});
				const model = ai.tutorModel();
				if (model && !session.turn && !again) startTurn(session, model);
				return { ok: true };
			}
		}
	}

	/**
	 * Starts a run of the learner's files in a workspace and answers at once: the run shows as
	 * `running` until its result lands as a message. The tutor reads along with a run; a check
	 * also asks it to reply.
	 */
	function runCode(
		session: Session,
		command: Extract<Command, { type: "run-code" }>,
	): CommandResult {
		if (!code.runner.availability.available)
			return {
				ok: false,
				error: {
					code: "no-code-runner",
					message: code.runner.availability.reason,
				},
			};
		const workspace = shownVisual(session.log.state, command.workspace)?.part
			.workspace;
		if (!workspace)
			return {
				ok: false,
				error: {
					code: "unknown-visual",
					message: `no workspace called "${command.workspace}"`,
				},
			};
		const stranger = Object.keys(command.files).find(
			(path) => !Object.hasOwn(workspace.files, path),
		);
		if (stranger !== undefined)
			return {
				ok: false,
				error: {
					code: "invalid-command",
					message: `the workspace has no file "${stranger}"`,
				},
			};
		const check = command.mode === "check" ? workspace.check : undefined;
		if (command.mode === "check" && !check)
			return {
				ok: false,
				error: {
					code: "invalid-command",
					message: "this workspace has no check",
				},
			};
		if (check && session.turn)
			return {
				ok: false,
				error: { code: "busy", message: "the tutor is still replying" },
			};
		if (session.log.state.running)
			return {
				ok: false,
				error: { code: "busy", message: "the last run is still going" },
			};

		const files = { ...workspace.files, ...command.files };
		session.log.publish({
			type: "running",
			running: { workspace: command.workspace, mode: command.mode },
		});
		void code.runner
			.run({
				image: workspace.image,
				files: { ...files, ...check?.files },
				command: check?.command ?? workspace.run,
			})
			.then((ran) => {
				session.log.publish({ type: "running" });
				ranCode(
					session,
					command,
					files,
					ran.ok ? { ok: true, ...ran.outcome } : ran,
				);
			});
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
		if (session.turn) session.quiet.push(note);
		else
			session.transcript.push({
				role: "user",
				content: note,
				timestamp: now(),
			});
		if (command.mode === "check" && model && !session.turn)
			startTurn(session, model);
	}

	/**
	 * The learner's pad, as it is now, becomes their message, and the tutor replies to it. The
	 * tutor reads what changed since the last send from this showing, and gets a picture only when
	 * the handwriting changed and its model can see pictures; otherwise it is told the handwriting
	 * changed.
	 */
	function sendPad(
		session: Session,
		command: Extract<Command, { type: "send-pad" }>,
	): CommandResult {
		const shown = shownVisual(session.log.state, command.pad);
		if (!shown?.part.pad)
			return {
				ok: false,
				error: {
					code: "unknown-visual",
					message: `no pad called "${command.pad}"`,
				},
			};
		const lines = command.lines.map((line) => line.trim()).filter(Boolean);
		const hand = command.handwriting;
		if (lines.length === 0 && !hand)
			return {
				ok: false,
				error: { code: "invalid-command", message: "the pad is empty" },
			};
		const before = lastPadSend(session.log.state.messages, command.pad);
		const change = padChange(before, {
			lines,
			...(hand ? { drawing: hand.drawing } : {}),
		});
		if (!change.lines && !change.drawing)
			return {
				ok: false,
				error: {
					code: "invalid-command",
					message: "nothing changed since the last send",
				},
			};
		// Handwriting the tutor already has needs no picture; new handwriting does, when the tutor can see it.
		const pictured =
			hand !== undefined &&
			change.drawing &&
			ai.setup.ai.model?.seesImages === true;
		const picture = pictured ? hand.png : undefined;
		if (pictured && (picture === undefined || !isPng(picture)))
			return {
				ok: false,
				error: {
					code: "invalid-command",
					message: "new handwriting needs its picture as a PNG",
				},
			};
		if (session.turn)
			return {
				ok: false,
				error: { code: "busy", message: "the tutor is still replying" },
			};
		const model = ai.tutorModel();
		if (!model)
			return {
				ok: false,
				error: { code: "not-connected", message: "connect an AI model first" },
			};
		const part: Part = {
			kind: "pad-sent",
			pad: command.pad,
			lines,
			...(hand ? { drawing: hand.drawing } : {}),
		};
		session.log.publish({
			type: "message-added",
			message: {
				id: messageId(newId()),
				role: "learner",
				status: "complete",
				parts: [part],
			},
		});
		const note = padNote(
			command.pad,
			lines,
			!hand ? "none" : picture ? "pictured" : "unseen",
			change,
		);
		// The tutor keeps only the newest picture of the pad, and none once the handwriting is wiped.
		if (change.drawing) forgetPadPictures(session.transcript, command.pad);
		session.transcript.push({
			role: "user",
			content: picture
				? [
						{ type: "text", text: note },
						{ type: "image", data: picture, mimeType: "image/png" },
					]
				: note,
			timestamp: now(),
		});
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
		void tidyWords(ai.backgroundModels(), words).then((tidied) => {
			if (tidied && tidied !== words)
				session.log.publish({
					type: "text-tidied",
					messageId: id,
					text: tidied,
				});
		});
	}

	/** Shows what is heard now, when it changed. */
	function publishListening(session: Session): void {
		const hearing = session.hearing;
		if (!hearing) return;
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
		)
			session.log.publish({ type: "listening", listening });
	}

	/** Keeps the live draft on the newest card that takes an answer, which can arrive while the learner talks. */
	function followOpenAsk(session: Session, hearing: Hearing): void {
		const ask = openAsk(session.log.state);
		if (ask?.id === hearing.answer?.answer.ask) return;
		hearing.answer?.stop();
		hearing.answer =
			ask &&
			eagerAnswer({
				ask,
				draft: session.log.state.answerDrafts?.[ask.id]?.text,
				models: () => ai.backgroundModels(),
				sums: () => hearing.sums.listening.sums,
				onChange: () => publishListening(session),
			});
	}

	/**
	 * "Lock it in": final once said, like tapping Lock in. Locks what the card holds once the draft
	 * caught up with the words up to the phrase, the heard draft or else what was typed, and ends
	 * the turn. With nothing to lock, or while the tutor replies, listening goes on.
	 */
	async function lockByVoice(
		session: Session,
		hearing: Hearing,
		answer: EagerAnswer,
	): Promise<void> {
		if (hearing.locking) return;
		hearing.locking = true;
		publishListening(session);
		// The draft may lag the words by a call or two; a lock that waits longer feels broken.
		await within(answer.settled(), draftWait);
		hearing.locking = false;
		if (session.hearing !== hearing || hearing.answer !== answer) return;
		const heard = hearing.sums.listening;
		const { ask, draft } = answer.answer;
		const text = draft ?? session.log.state.answerDrafts?.[ask]?.text;
		if (
			!text?.trim() ||
			!lockAnswer(
				session,
				ask,
				text,
				withQueued(
					session.log.state.queued,
					withoutLock(heard.words),
					heard.sums,
				),
			).ok
		) {
			// Nothing to lock (or the tutor is still replying): they keep talking.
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
		if (session.turn)
			return {
				ok: false,
				error: { code: "busy", message: "the tutor is still replying" },
			};
		const asked = asks(session.log.state).find((a) => a.id === ask);
		if (!asked)
			return {
				ok: false,
				error: {
					code: "unknown-ask",
					message: `the tutor asked nothing called "${ask}"`,
				},
			};
		// The app owns the lock: an answer, once given, stays.
		if (asked.answered)
			return {
				ok: false,
				error: {
					code: "already-answered",
					message: "that question is already answered",
				},
			};
		const text = given?.trim() ?? "";
		if (given !== undefined && !text)
			return {
				ok: false,
				error: {
					code: "invalid-command",
					message: "an answer needs text, or dontKnow",
				},
			};
		const model = ai.tutorModel();
		if (!model)
			return {
				ok: false,
				error: { code: "not-connected", message: "connect an AI model first" },
			};
		if (session.log.state.answerDrafts?.[ask])
			session.log.publish({ type: "answer-drafted", ask });
		if (session.log.state.queued) session.log.publish({ type: "words-queued" });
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
		const id = messageId(newId());
		session.log.publish({
			type: "message-added",
			message: { id, role: "learner", status: "complete", parts },
		});
		if (said) tidy(session, id, said);
		const locked = `(My locked answer to ${ask}: ${given === undefined ? "I don't know." : text})`;
		session.transcript.push({
			role: "user",
			content: said ? `${locked}\n${spokenNote(said, sums)}` : locked,
			timestamp: now(),
		});
		startTurn(session, model);
		return { ok: true };
	}

	function stopHearing(session: Session): void {
		session.hearing?.sums.stop();
		session.hearing?.answer?.stop();
		session.hearing = undefined;
		if (session.log.state.listening) session.log.publish({ type: "listening" });
	}

	async function addMaterial(
		id: ConversationId,
		file: IncomingFile,
	): Promise<AddMaterialResult> {
		const session = sessions.get(id);
		if (!session)
			return {
				ok: false,
				error: {
					code: "unknown-conversation",
					message: `no conversation "${id}"`,
				},
			};
		let material;
		try {
			material = await library.add(file);
		} catch (error) {
			if (error instanceof MaterialProblem)
				return {
					ok: false,
					error: { code: "unreadable-material", message: error.message },
				};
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
		if (model && !session.turn) startTurn(session, model);
		return { ok: true, material: material.id };
	}

	return {
		async execute(command, device = "mac") {
			if ("conversationId" in command) return converse(command, device);
			if (
				command.type === "retry-reading" ||
				command.type === "remove-material"
			)
				return library.execute(command);
			if (command.type === "stop-lesson" || command.type === "resume-lesson")
				return lessonCommand(command);
			if (command.type === "undo-teaching")
				return library.undoTeaching(command.change)
					? { ok: true }
					: {
							ok: false,
							error: {
								code: "unknown-teaching",
								message: `no adopted teaching change "${command.change}"`,
							},
						};
			if (command.type === "forget-fact")
				return library.forget(command.fact)
					? { ok: true }
					: {
							ok: false,
							error: {
								code: "unknown-fact",
								message: `no fact "${command.fact}"`,
							},
						};
			if (
				command.type === "choose-search" ||
				command.type === "set-search-key" ||
				command.type === "forget-search-key"
			)
				return search.execute(command);
			if (
				command.type === "turn-on-code" ||
				command.type === "turn-off-code" ||
				command.type === "clear-code-languages"
			)
				return code.execute(command);
			return ai.execute(command);
		},
		addMaterial,
		get library() {
			return library.library;
		},
		subscribeLibrary: (listener) => library.subscribe(listener),
		subscribeChats(listener) {
			if (pastChats) listener(pastChats);
			chatListeners.add(listener);
			return () => chatListeners.delete(listener);
		},
		async pastChat(id) {
			if (!isChatKey(id) || id === mainKey) return undefined;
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
			const send = () =>
				subscribed &&
				listener({ ...ai.setup, search: search.setup, code: code.setup });
			const stops = [
				ai.subscribe(send),
				search.subscribe(send),
				code.subscribe(send),
			];
			subscribed = true;
			send();
			return () => stops.forEach((stop) => stop());
		},
	};
}

/** Characters of material a lesson is briefed with: plenty for one idea, small next to a model's context. */
const lessonSourceBudget = 24_000;

/** How long ending a spoken turn waits for the card's draft to catch up with the words, in milliseconds. */
const draftWait = 3000;

/** Settles when `promise` does or after `ms`, whichever is first. */
async function within(promise: Promise<void>, ms: number): Promise<void> {
	let timer: ReturnType<typeof setTimeout> | undefined;
	await Promise.race([
		promise,
		new Promise<void>((resolve) => (timer = setTimeout(resolve, ms))),
	]);
	clearTimeout(timer);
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
	if (said.length === 0) return undefined;
	return {
		conversation: conversationId(key),
		startedAt: Number(key.slice("chat-".length)),
		preview: messageText(said[0]!).trim().slice(0, 160),
		turns: said.length,
	};
}

/** The visual on screen under `name`: the latest one shown with it, and the index of its message. */
function shownVisual(
	state: Pick<Conversation, "messages">,
	name: string,
): { readonly part: VisualPart; readonly index: number } | undefined {
	for (let index = state.messages.length - 1; index >= 0; index--) {
		const part = state.messages[index]!.parts.find(
			(p): p is VisualPart => p.kind === "visual" && p.name === name,
		);
		if (part) return { part, index };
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
		if (message.role !== "user" || typeof message.content === "string") return;
		if (
			!message.content.some(
				(c) => c.type === "text" && c.text.startsWith(from),
			) ||
			!message.content.some((c) => c.type === "image")
		)
			return;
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
