import {
	type ConversationId,
	type LessonId,
	type Library,
	type MaterialId,
	type Message,
	type MessageId,
	messageText,
	type PadSentPart,
	type VisualPart,
} from "@flawlezz/protocol";
import {
	useCallback,
	useEffect,
	useEffectEvent,
	useLayoutEffect,
	useMemo,
	useRef,
	useState,
} from "react";
import { TypingDots } from "../controls.tsx";
import type { EngineClient, SendFailure } from "../engine/client.ts";
import { LessonCard } from "../lesson/LessonCard.tsx";
import { VisualCard, VisualPane, visualKind } from "../visual/VisualPane.tsx";
import { PadSentCard } from "../workspace/PadSentCard.tsx";
import type { PadSending } from "../workspace/PadView.tsx";
import { TutorCodeCard } from "../workspace/TutorCodeCard.tsx";
import {
	newestShowing,
	outcome,
	runsOf,
	sendsOf,
	sentBefore,
} from "../workspace/workspace.ts";
import { Composer } from "./Composer.tsx";
import { layoutChat, type TutorTextIn } from "./chat-layout.ts";
import { MaterialChip, ReadingCard } from "./Material.tsx";
import { SourceCard } from "./SourceCard.tsx";
import { TeachingCard } from "./TeachingCard.tsx";
import {
	type CardDrafts,
	CardDraftsContext,
	type LockedAnswer,
	TutorText,
} from "./TutorText.tsx";
import { useConversation } from "./use-conversation.ts";
import "../workspace/workspace.css";
import { juice } from "../juice/juice.ts";
import { device } from "../phone/link.ts";
import { SaidBubble, SumChips } from "../voice/Listening.tsx";
import { useVoiceCommands } from "../voice/use-voice.ts";

interface ConversationPaneProps {
	readonly client: EngineClient;
	readonly conversationId: ConversationId;
	readonly library: Library;
	/** Goes to a lesson from its card. */
	readonly onOpenLesson?: (lesson: LessonId) => void;
	/** An earlier chat: shown as it was, with nothing to send or press. */
	readonly readOnly?: boolean;
	/** The tutor's model reads pictures, so the pad offers handwriting. */
	readonly seesImages?: boolean | undefined;
}

const workspaceLingerMs = 1600;

interface ShownVisual {
	readonly shown?:
		| { readonly id: MessageId; readonly part: VisualPart }
		| undefined;
	readonly show: (id: MessageId) => void;
	readonly close: () => void;
}

/**
 * Which visual is beside the chat. A new one the tutor shows takes the spot; the tutor or the
 * learner can put it away, and its card in the chat brings it back.
 */
function useShownVisual(messages: readonly Message[]): ShownVisual {
	const [shownId, setShownId] = useState<MessageId>();
	const latest = messages.findLast((m) => m.parts[0]?.kind === "visual");
	const latestClosed = messages.findLast(
		(m) => m.parts[0]?.kind === "visual-closed",
	);
	const seen = useRef<{ visual?: MessageId; closed?: MessageId }>({});

	// Only a new visual moves the spot; other messages arriving do not.
	const showNewVisual = useEffectEvent((visual: Message) => {
		const [part] = visual.parts;
		if (part?.kind !== "visual") {
			return;
		}
		const { name } = part;
		const closedAfter = messages
			.slice(messages.indexOf(visual))
			.some(
				(m) => m.parts[0]?.kind === "visual-closed" && m.parts[0].name === name,
			);
		if (!closedAfter) {
			setShownId(visual.id);
		}
	});
	const closeVisual = useEffectEvent((closed: Message) => {
		const name =
			closed.parts[0]?.kind === "visual-closed"
				? closed.parts[0].name
				: undefined;
		const close = () =>
			setShownId((current) => {
				const part = messages.find((m) => m.id === current)?.parts[0];
				return part?.kind === "visual" && part.name === name
					? undefined
					: current;
			});
		// A workspace the tutor closes right after a run stays a moment, so its result (and a passed check's celebration) lands first.
		const closing = messages.find((m) => m.id === shownId)?.parts[0];
		// No cleanup: closing by name is safe to do late, and a cleared timer would never be set again.
		if (
			closing?.kind !== "visual" ||
			!closing.workspace ||
			closing.name !== name
		) {
			close();
		} else {
			setTimeout(close, workspaceLingerMs);
		}
	});
	useEffect(() => {
		if (!latest || latest.id === seen.current.visual) {
			return;
		}
		seen.current.visual = latest.id;
		showNewVisual(latest);
	}, [latest]);
	useEffect(() => {
		if (!latestClosed || latestClosed.id === seen.current.closed) {
			return;
		}
		seen.current.closed = latestClosed.id;
		closeVisual(latestClosed);
	}, [latestClosed]);

	const message = messages.find((m) => m.id === shownId);
	const part = message?.parts[0];
	return useMemo(
		() => ({
			shown:
				message && part?.kind === "visual"
					? { id: message.id, part }
					: undefined,
			show: setShownId,
			close: () => setShownId(undefined),
		}),
		[message, part],
	);
}

interface MessageViewProps {
	readonly message: Message;
	/** The text as laid out across the chat; defaults to the message's own text. */
	readonly text?: string | undefined;
	/** A tutor message the conversation has moved past: its quiet parts and buttons fade away. */
	readonly past?: boolean;
	readonly onSay?: ((text: string) => void) | undefined;
	readonly onAnswer?:
		| ((ask: string, answer: LockedAnswer) => Promise<boolean>)
		| undefined;
	readonly answers: ReadonlyMap<string, LockedAnswer>;
	readonly library: Library;
	readonly onRetry: (material: MaterialId) => void;
	readonly lessonActions: {
		readonly open: (lesson: LessonId) => void;
		readonly resume: (lesson: LessonId) => Promise<void>;
	};
	readonly visual: ShownVisual;
	/** For a pad send: the send from that pad before it. */
	readonly padBefore?: PadSentPart | undefined;
}

function MessageView(props: MessageViewProps) {
	const { message, text = messageText(message) } = props;
	const [first] = message.parts;
	const card = first && partCard(first, props);
	if (card !== undefined) {
		return card;
	}
	if (message.role === "learner") {
		return <LearnerMessage message={message} text={text} />;
	}
	return (
		<TutorMessage
			message={message}
			text={text}
			past={props.past ?? false}
			onSay={props.onSay}
			onAnswer={props.onAnswer}
			answers={props.answers}
		/>
	);
}

/**
 * A message whose first part is a card of its own, or changes other cards and shows nothing
 * (null); undefined for a message shown as its text.
 */
function partCard(
	first: Message["parts"][number],
	{
		message,
		onSay,
		library,
		onRetry,
		lessonActions,
		visual,
		padBefore,
	}: MessageViewProps,
): React.ReactNode | undefined {
	switch (first.kind) {
		// A closed visual and a verdict change other cards; they show nothing of their own.
		case "visual-closed":
		case "verdict":
			return null;
		// A locked answer shows inside its question's card; what they said with it is a quiet bubble.
		case "answer":
			return first.said ? (
				<SaidBubble words={first.tidied ?? first.said} />
			) : null;
		case "source":
			return <SourceCard source={first} />;
		case "visual":
			return (
				<VisualCard
					title={first.title}
					kind={visualKind(first)}
					showing={visual.shown?.id === message.id}
					onShow={() => visual.show(message.id)}
				/>
			);
		case "tutor-code":
			return <TutorCodeCard part={first} />;
		case "pad-sent":
			return (
				<PadSentCard
					part={first}
					{...(padBefore ? { before: padBefore } : {})}
				/>
			);
		case "code-run": {
			const { tone, chip } = outcome(first);
			return (
				<div className="code-run-chip" data-tone={tone}>
					{chip}
				</div>
			);
		}
		case "material":
			return (
				<MaterialChip
					name={first.name}
					material={library.materials.find((m) => m.id === first.material)}
				/>
			);
		case "reading":
			return (
				<ReadingCard id={first.material} library={library} onRetry={onRetry} />
			);
		case "teaching":
			return <TeachingCard id={first.change} library={library} onSay={onSay} />;
		case "lesson":
			return (
				<LessonCard
					id={first.lesson}
					library={library}
					onOpen={lessonActions.open}
					onResume={lessonActions.resume}
				/>
			);
		default:
			return undefined;
	}
}

function LearnerMessage({ message, text }: { message: Message; text: string }) {
	// Spoken words show tidied once they are ready; the words as heard stay for the tutor.
	const tidied = message.parts.find((part) => part.kind === "text")?.tidied;
	const bubble = (
		<div
			className="bubble bubble-learner"
			data-status={message.status}
			data-tidied={tidied !== undefined || undefined}
		>
			{tidied ?? text}
		</div>
	);
	const spoken = message.parts.find((part) => part.kind === "sums");
	return spoken ? (
		<div className="learner-said">
			{bubble}
			<SumChips sums={spoken.sums} />
		</div>
	) : (
		bubble
	);
}

function TutorMessage({
	message,
	text,
	past,
	onSay,
	onAnswer,
	answers,
}: Pick<MessageViewProps, "message" | "onSay" | "onAnswer" | "answers"> & {
	text: string;
	past: boolean;
}) {
	const waiting = message.status === "streaming" && text === "";
	// A message whose blocks all moved elsewhere (updated above, pinned) leaves no empty gap.
	if (!waiting && text.trim() === "") {
		return null;
	}
	return (
		<div
			className="tutor-message"
			data-status={message.status}
			data-past={past || undefined}
		>
			{waiting ? (
				<div className="tutor-text">
					<div className="say">
						<TypingDots label="The tutor is thinking" />
					</div>
				</div>
			) : (
				<TutorText
					text={text}
					onSay={onSay}
					onAnswer={message.status === "complete" ? onAnswer : undefined}
					answers={answers}
				/>
			)}
		</div>
	);
}

/** The learner's locked answers with the tutor's verdicts, by ask name; the same map until one is added. */
function useStableAnswers(
	messages: readonly Message[],
): ReadonlyMap<string, LockedAnswer> {
	const previous = useRef<{
		count: number;
		answers: ReadonlyMap<string, LockedAnswer>;
	}>({ count: 0, answers: new Map() });
	const parts = messages.flatMap((message) =>
		message.parts.filter(
			(part) => part.kind === "answer" || part.kind === "verdict",
		),
	);
	if (parts.length !== previous.current.count) {
		const verdicts = new Map(
			parts.flatMap((part) =>
				part.kind === "verdict" ? [[part.ask, part.verdict] as const] : [],
			),
		);
		const answers = parts.flatMap((part) =>
			part.kind === "answer" ? [part] : [],
		);
		previous.current = {
			count: parts.length,
			answers: new Map(
				answers.map((part) => [
					part.ask,
					{
						text: part.text,
						...(part.dontKnow ? { dontKnow: true } : {}),
						...(verdicts.has(part.ask)
							? { verdict: verdicts.get(part.ask) }
							: {}),
					},
				]),
			),
		};
	}
	return previous.current.answers;
}

/**
 * The learner said something the tutor answers. A Run is read along with quietly, so it does
 * not move the conversation on: the tutor's last message keeps its buttons.
 */
function speaks(message: Message): boolean {
	const [first] = message.parts;
	return (
		message.role === "learner" &&
		!(first?.kind === "code-run" && first.mode === "run")
	);
}

/** The one line under the chat: reconnecting, a file being added, or what went wrong. */
function noticeOf({
	reconnecting,
	adding,
	sendFailure,
	failure,
}: {
	reconnecting: boolean;
	adding: string | undefined;
	sendFailure: SendFailure | undefined;
	failure: string | undefined;
}): string | undefined {
	if (reconnecting) {
		return "Reconnecting to the engine…";
	}
	if (adding) {
		return `Adding ${adding}…`;
	}
	if (sendFailure) {
		return sendFailureText(sendFailure);
	}
	return failure;
}

function sendFailureText(failure: SendFailure): string {
	switch (failure.code) {
		case "busy":
			return "The tutor is still answering. Wait a moment, or stop the reply.";
		case "unreachable":
			return "Couldn't reach the engine. Your message wasn't sent.";
		case "not-connected":
			return "Connect an AI model first.";
		case "invalid-command":
		case "unknown-conversation":
		case "nothing-to-answer":
		case "nothing-queued":
		case "unknown-provider":
		case "unknown-model":
		case "unknown-material":
		case "unreadable-material":
		case "unknown-ask":
		case "unknown-lesson":
		case "unknown-fact":
		case "unknown-teaching":
		case "search-not-ready":
		case "key-rejected":
		case "unknown-visual":
		case "no-code-runner":
			return `That didn't work: ${failure.message}`;
		case "already-answered":
			return "That answer is locked in already.";
		case "lesson-not-open":
			return "That lesson isn't running any more.";
		case "lesson-not-stopped":
			return "That lesson is already open.";
	}
}

/**
 * Reports files dropped anywhere on the window while `enabled`, and whether files are being
 * dragged over it. Counts enter and leave events, which fire for every child element crossed.
 */
function useFileDrop(
	onFiles: (files: File[]) => void,
	enabled: boolean,
): boolean {
	const [dragging, setDragging] = useState(false);
	const latest = useRef(onFiles);
	latest.current = onFiles;
	useEffect(() => {
		if (!enabled) {
			return;
		}
		let depth = 0;
		const hasFiles = (event: DragEvent) =>
			event.dataTransfer?.types.includes("Files") ?? false;
		const enter = (event: DragEvent) => {
			if (!hasFiles(event)) {
				return;
			}
			event.preventDefault();
			depth++;
			setDragging(true);
		};
		const over = (event: DragEvent) => {
			if (hasFiles(event)) {
				event.preventDefault();
			}
		};
		const leave = (event: DragEvent) => {
			if (!hasFiles(event)) {
				return;
			}
			depth = Math.max(0, depth - 1);
			if (depth === 0) {
				setDragging(false);
			}
		};
		const drop = (event: DragEvent) => {
			if (!hasFiles(event)) {
				return;
			}
			event.preventDefault();
			depth = 0;
			setDragging(false);
			const files = [...(event.dataTransfer?.files ?? [])];
			if (files.length > 0) {
				latest.current(files);
			}
		};
		globalThis.addEventListener("dragenter", enter);
		globalThis.addEventListener("dragover", over);
		globalThis.addEventListener("dragleave", leave);
		globalThis.addEventListener("drop", drop);
		return () => {
			globalThis.removeEventListener("dragenter", enter);
			globalThis.removeEventListener("dragover", over);
			globalThis.removeEventListener("dragleave", leave);
			globalThis.removeEventListener("drop", drop);
			setDragging(false);
		};
	}, [enabled]);
	return dragging;
}

/** How close to the bottom, in pixels, still counts as reading the newest message. */
const nearBottom = 48;

/**
 * Whether the log keeps following new messages after it scrolled from `from` to `to`, leaving
 * `gap` pixels below what shows. Near the bottom it follows. Only the learner scrolling up stops
 * it: content that grows again before the scroll event arrives (a visual opening, a formula
 * rendering) also leaves a gap, but the log never moves up for it.
 */
export function keepsFollowing(
	following: boolean,
	{ from, to, gap }: { from: number; to: number; gap: number },
): boolean {
	if (gap < nearBottom) {
		return true;
	}
	return to < from ? false : following;
}

/** Keeps the log scrolled to the newest message, unless the learner scrolled up to read. */
function useStickToBottom(content: unknown) {
	const ref = useRef<HTMLDivElement>(null);
	const pinned = useRef<boolean>(true);
	// The content the log last followed; only new content scrolls it before paint.
	const followed = useRef<unknown>(undefined);
	useEffect(() => {
		const element = ref.current;
		if (!element) {
			return;
		}
		let top = element.scrollTop;
		const onScroll = () => {
			pinned.current = keepsFollowing(pinned.current, {
				from: top,
				to: element.scrollTop,
				gap: element.scrollHeight - element.scrollTop - element.clientHeight,
			});
			top = element.scrollTop;
		};
		// Content also grows without new messages: fonts and formulas render, cards animate in, a fold opens.
		const follow = new ResizeObserver(() => {
			if (pinned.current) {
				element.scrollTop = element.scrollHeight;
			}
		});
		const watch = () => {
			follow.disconnect();
			follow.observe(element);
			for (const child of element.children) {
				follow.observe(child);
			}
		};
		const children = new MutationObserver(watch);
		watch();
		children.observe(element, { childList: true });
		element.addEventListener("scroll", onScroll, { passive: true });
		return () => {
			element.removeEventListener("scroll", onScroll);
			children.disconnect();
			follow.disconnect();
		};
	}, []);
	useLayoutEffect(() => {
		if (followed.current === content) {
			return;
		}
		followed.current = content;
		const element = ref.current;
		if (element && pinned.current) {
			element.scrollTop = element.scrollHeight;
		}
	}, [content]);
	return ref;
}

/**
 * One conversation, with everything the learner does in it: the tutor's laid out messages,
 * questions to lock answers into, material to drop in, and the composer. The main chat and
 * every lesson are this pane in a different frame.
 */
export function ConversationPane({
	client,
	conversationId,
	library,
	onOpenLesson,
	readOnly = false,
	seesImages = false,
}: ConversationPaneProps) {
	const { conversation, connection, failure } = useConversation(
		client,
		conversationId,
	);
	const [sendFailure, setSendFailure] = useState<SendFailure>();
	const [adding, setAdding] = useState<string>();
	const replying = conversation.messages.some(
		(message) => message.status === "streaming",
	);
	const log = useStickToBottom(conversation.messages);
	// Only the newest tutor message offers buttons; tutor messages before the learner's last word are past and fade.
	const latestTutor = conversation.messages.findLast(
		(message) =>
			message.role === "tutor" &&
			message.parts.some((part) => part.kind === "text"),
	)?.id;
	const lastLearner = conversation.messages.findLastIndex(speaks);
	const layout = useMemo(() => {
		let turn = 0;
		const tutorTexts: TutorTextIn[] = [];
		for (const m of conversation.messages) {
			if (speaks(m)) {
				turn++;
			} else if (m.role !== "learner") {
				tutorTexts.push({ id: m.id, text: messageText(m), turn });
			}
		}
		return layoutChat(tutorTexts);
	}, [conversation.messages]);
	const report = useCallback(
		(result: { ok: true } | { ok: false; error: SendFailure }) => {
			setSendFailure(result.ok ? undefined : result.error);
			return result.ok;
		},
		[],
	);
	const say = useCallback(
		async (text: string) =>
			report(await client.send({ type: "say", conversationId, text })),
		[client, conversationId, report],
	);
	const voice = useVoiceCommands(
		client,
		conversationId,
		conversation.listening,
		report,
	);
	// Juice holds its sounds while the learner talks.
	const talking = conversation.listening !== undefined;
	useEffect(() => {
		juice.talking(talking);
		return () => juice.talking(false);
	}, [talking]);

	// Stable while nothing they depend on changes, so finished messages skip re-rendering as a reply streams in.
	const sayFromButton = useMemo(
		() =>
			replying || readOnly
				? undefined
				: (text: string) => {
						say(text);
					},
		[replying, readOnly, say],
	);
	const answers = useStableAnswers(conversation.messages);
	const answer = useMemo(
		() =>
			replying || readOnly
				? undefined
				: async (ask: string, given: LockedAnswer) =>
						report(
							await client.send({
								type: "answer",
								conversationId,
								ask,
								text: given.text,
								...(given.dontKnow ? { dontKnow: true } : {}),
							}),
						),
		[replying, readOnly, client, conversationId, report],
	);
	const heard = voice.listening?.answer;
	const saved = conversation.answerDrafts;
	const drafts = useMemo<CardDrafts>(
		() => ({
			heard,
			saved,
			onDraft: readOnly
				? undefined
				: (ask, text) => {
						client.send({
							type: "draft-answer",
							conversationId,
							ask,
							text,
						});
					},
		}),
		[heard, saved, readOnly, client, conversationId],
	);
	const lessonActions = useMemo(
		() => ({
			open: (lesson: LessonId) => onOpenLesson?.(lesson),
			// Once resumed, the lesson opening takes the learner there.
			resume: async (lesson: LessonId) => {
				report(await client.send({ type: "resume-lesson", lesson }));
			},
		}),
		[client, onOpenLesson, report],
	);

	/** Adds files one after another, so they show in the order they were dropped. */
	async function addFiles(files: readonly File[]) {
		for (const file of files) {
			setAdding(file.name);
			// biome-ignore lint/performance/noAwaitInLoops: one after another, so the files show in the order they were dropped
			report(await client.addMaterial(conversationId, file));
		}
		setAdding(undefined);
	}
	const visual = useShownVisual(conversation.messages);
	const reportVisual = useCallback(
		(name: string, problem: string) =>
			client.send({
				type: "report-visual",
				conversationId,
				name,
				problem,
			}),
		[client, conversationId],
	);
	const runCode = useCallback(
		async (mode: "run" | "check", files: Readonly<Record<string, string>>) => {
			const name = visual.shown?.part.name;
			return (
				name !== undefined &&
				report(
					await client.send({
						type: "run-code",
						conversationId,
						workspace: name,
						mode,
						files,
					}),
				)
			);
		},
		[client, conversationId, report, visual.shown?.part.name],
	);

	const sendPad = useCallback(
		async (sending: PadSending) => {
			const name = visual.shown?.part.name;
			return (
				name !== undefined &&
				report(
					await client.send({
						type: "send-pad",
						conversationId,
						pad: name,
						...sending,
					}),
				)
			);
		},
		[client, conversationId, report, visual.shown?.part.name],
	);

	const dragging = useFileDrop(
		(files) => addFiles(files),
		connection === "connected" && !readOnly,
	);
	const retry = useCallback(
		(material: MaterialId) => client.send({ type: "retry-reading", material }),
		[client],
	);

	const notice = noticeOf({
		// On the phone the line above the app already says the Mac is out of reach.
		reconnecting: connection === "reconnecting" && device === "mac",
		adding,
		sendFailure,
		failure,
	});
	const { shown } = visual;

	return (
		<div className="conversation" data-visual={visual.shown ? true : undefined}>
			<div className="conversation-main">
				{dragging && (
					<div className="drop-zone" aria-hidden={true}>
						<p className="drop-zone-text">
							Drop to add to your material
							<small>
								PDFs, notes and pictures. I'll read them while we talk.
							</small>
						</p>
					</div>
				)}
				<div
					className="chat-log"
					ref={log}
					role="log"
					aria-live="polite"
					aria-busy={replying}
				>
					{layout.pinned.length > 0 && (
						// biome-ignore lint/a11y/useSemanticElements: a card of tutor notes, not a set of form controls, which a fieldset is for
						<div
							className="chat-pinned"
							role="group"
							aria-label="Pinned by the tutor"
						>
							{layout.pinned.map((block) => (
								<TutorText
									key={block.name}
									text={block.text}
									onSay={sayFromButton}
								/>
							))}
						</div>
					)}
					<div className="chat-column">
						<CardDraftsContext.Provider value={drafts}>
							{conversation.messages.map((message, index) => (
								<MessageView
									key={message.id}
									message={message}
									text={layout.texts.get(message.id)}
									past={message.role === "tutor" && index < lastLearner}
									// A teaching proposal stays answerable while the tutor's question about it follows below.
									onSay={
										message.id === latestTutor ||
										message.parts[0]?.kind === "teaching"
											? sayFromButton
											: undefined
									}
									onAnswer={answer}
									answers={answers}
									library={library}
									onRetry={retry}
									lessonActions={lessonActions}
									visual={visual}
									padBefore={sentBefore(conversation.messages, index)}
								/>
							))}
						</CardDraftsContext.Provider>
						{notice ? <p className="chat-notice">{notice}</p> : null}
					</div>
				</div>
				{!readOnly && (
					<div className="chat-dock">
						<Composer
							replying={replying}
							disabled={connection !== "connected"}
							onSay={say}
							onStop={() => client.send({ type: "stop", conversationId })}
							onFiles={(files) => addFiles(files)}
							voice={voice}
							listening={voice.listening}
							{...(conversation.queued ? { queued: conversation.queued } : {})}
							onSendQueued={async () => {
								report(
									await client.send({ type: "send-queued", conversationId }),
								);
							}}
							onDropQueued={() => {
								client.send({ type: "drop-queued", conversationId });
							}}
						/>
					</div>
				)}
			</div>
			{shown
				? (() => {
						// Commands go to the newest showing of a visual, so an older one is only for looking back.
						const looking =
							readOnly || !newestShowing(conversation.messages, shown.id);
						return (
							<VisualPane
								key={shown.id}
								visual={shown.part}
								library={library}
								onClose={visual.close}
								onProblem={(problem) => reportVisual(shown.part.name, problem)}
								workspace={{
									draftKey: `flawlezz.workspace.${conversationId}.${shown.id}`,
									runs: runsOf(conversation.messages, shown.id),
									running:
										conversation.running?.workspace === shown.part.name
											? conversation.running
											: undefined,
									onRun: looking ? undefined : runCode,
									replying,
									readOnly: looking,
								}}
								pad={{
									draftKey: `flawlezz.pad.${conversationId}.${shown.id}`,
									sends: sendsOf(conversation.messages, shown.id),
									onSend: looking ? undefined : sendPad,
									replying,
									readOnly: looking,
									canWrite: seesImages,
								}}
							/>
						);
					})()
				: null}
		</div>
	);
}
