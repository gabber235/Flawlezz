import {
	useEffect,
	useLayoutEffect,
	useRef,
	useState,
	type KeyboardEvent,
	type SyntheticEvent,
} from "react";
import type { Listening, QueuedWords } from "@flawlezz/protocol";
import {
	LiveSums,
	LiveWords,
	MicButton,
	SumChips,
} from "../voice/Listening.tsx";
import { voiceShell } from "../voice/shell.ts";
import { useVoiceTurn, type VoiceCommands } from "../voice/use-voice.ts";
import { useSendWhenReady } from "./send-when-ready.ts";

interface ComposerProps {
	readonly replying: boolean;
	readonly disabled: boolean;
	/** Sends the text; resolves true when the engine accepted it, so the draft can clear. */
	readonly onSay: (text: string) => Promise<boolean>;
	readonly onStop: () => void;
	/** Files picked with the add button, to add as material. */
	readonly onFiles: (files: File[]) => void;
	/** Talking instead of typing, for this conversation; the microphone shows only when the page has voice. */
	readonly voice: VoiceCommands;
	/** What the engine made of the words so far, while the learner talks. */
	readonly listening?: Listening | undefined;
	/** Spoken words waiting to be sent, locked in with a card, or dropped. */
	readonly queued?: QueuedWords;
	readonly onSendQueued?: () => void;
	readonly onDropQueued?: () => void;
}

/** The kinds of file the engine can read; the picker offers only these. */
const readable =
	".pdf,.txt,.md,.markdown,.csv,.tex,image/png,image/jpeg,image/gif,image/webp";

export function Composer({
	replying,
	disabled,
	onSay,
	onStop,
	onFiles,
	voice,
	listening,
	queued,
	onSendQueued,
	onDropQueued,
}: ComposerProps) {
	const turn = useVoiceTurn(voice);
	const talking = turn.phase !== "idle";
	const picker = useRef<HTMLInputElement>(null);
	const [draft, setDraft] = useState("");
	const [sending, setSending] = useState(false);
	const input = useRef<HTMLTextAreaElement>(null);
	const canSend = draft.trim() !== "" && !replying && !disabled && !sending;
	// Enter while the screen still reaches the engine counts: the draft goes out once it is there.
	const whenReady = useSendWhenReady(!disabled, () => {
		submit();
	});

	// After every render the box fits its text, which only the draft changes; fitting again changes nothing.
	useLayoutEffect(() => {
		const element = input.current;
		if (!element) {
			return;
		}
		element.style.height = "auto";
		element.style.height = `${Math.min(element.scrollHeight, 180)}px`;
		// It scrolls only once it reaches its cap. Below that, scrollHeight is rounded to whole pixels
		// and can fall a fraction short of the text when the window is zoomed, which would add scrollbars.
		element.style.overflowY = element.scrollHeight > 180 ? "auto" : "hidden";
	});

	async function submit(event?: SyntheticEvent) {
		event?.preventDefault();
		if (disabled && draft.trim() !== "" && !replying && !sending) {
			whenReady.ask();
			return;
		}
		if (!canSend) {
			return;
		}
		setSending(true);
		const accepted = await onSay(draft.trim());
		setSending(false);
		if (accepted) {
			setDraft("");
		}
		input.current?.focus();
	}

	// The engine ends the turn itself when "lock it in" locked the card; the microphone stops with it.
	const heardOnce = useRef<boolean>(false);
	useEffect(() => {
		if (!talking) {
			heardOnce.current = false;
		} else if (listening) {
			heardOnce.current = true;
		} else if (heardOnce.current && turn.phase === "listening") {
			turn.finish(false);
		}
	}, [talking, listening, turn]);

	// Once they said to lock it in, the turn is over on screen: no more recording shown, even
	// though the microphone only closes when the engine has locked the card.
	const locking = listening?.answer?.locking === true;
	const recording = turn.phase === "listening" && !locking;

	// Escape drops what was said, wherever focus is.
	useEffect(() => {
		if (!talking) {
			return;
		}
		const cancel = (event: globalThis.KeyboardEvent) => {
			if (event.key === "Escape") {
				turn.finish(false);
			}
		};
		globalThis.addEventListener("keydown", cancel);
		return () => globalThis.removeEventListener("keydown", cancel);
	}, [talking, turn]);

	function onKeyDown(event: KeyboardEvent<HTMLTextAreaElement>) {
		if (
			event.key === "Enter" &&
			!event.shiftKey &&
			!event.nativeEvent.isComposing
		) {
			submit(event);
		}
	}

	if (talking) {
		return (
			<div className="composer-stack">
				<LiveSums sums={listening?.sums ?? []} />
				<div className="composer" data-listening={true}>
					<button
						type="button"
						className="voice-cancel"
						onClick={() => turn.finish(false)}
						aria-label="Cancel, drop what you said"
						title="Cancel (Esc)"
					>
						<svg width="14" height="14" viewBox="0 0 14 14" aria-hidden={true}>
							<path d="M3 3l8 8M11 3l-8 8" />
						</svg>
					</button>
					<LiveWords
						words={turn.words}
						mark={listening?.answer?.from}
						done={locking}
					/>
					<MicButton
						live={recording}
						busy={!recording}
						disabled={!recording}
						onClick={() => turn.finish(true)}
					/>
				</div>
			</div>
		);
	}

	return (
		<div className="composer-stack">
			{queued ? (
				// biome-ignore lint/a11y/useSemanticElements: spoken words waiting to be sent, shown as a card, not a set of form controls, which a fieldset is for
				<div
					className="voice-queued"
					role="group"
					aria-label="Spoken words, ready to send"
				>
					<p className="voice-queued-kick">Ready to send</p>
					<p className="voice-queued-words">{queued.words}</p>
					{queued.sums.length > 0 ? <SumChips sums={queued.sums} /> : null}
					<div className="voice-queued-actions">
						<button
							type="button"
							className="press-button"
							disabled={replying || disabled}
							onClick={onSendQueued}
						>
							Send
						</button>
						{voiceShell === undefined ? null : (
							<button
								type="button"
								className="text-button"
								disabled={disabled}
								onClick={turn.start}
							>
								Talk more
							</button>
						)}
						<button
							type="button"
							className="text-button"
							onClick={onDropQueued}
						>
							Discard
						</button>
					</div>
				</div>
			) : null}
			{turn.problem ? (
				<p className="voice-problem" role="alert">
					{turn.problem}
				</p>
			) : null}
			<form className="composer" onSubmit={submit}>
				<button
					type="button"
					className="composer-add"
					disabled={disabled}
					onClick={() => picker.current?.click()}
					aria-label="Add material"
					title="Add a PDF, notes or a picture"
				>
					<svg width="18" height="18" viewBox="0 0 18 18" aria-hidden={true}>
						<path
							d="M9 3v12M3 9h12"
							stroke="currentColor"
							strokeWidth="2.2"
							strokeLinecap="round"
						/>
					</svg>
				</button>
				<input
					ref={picker}
					type="file"
					accept={readable}
					multiple={true}
					hidden={true}
					onChange={(event) => {
						const files = [...(event.target.files ?? [])];
						event.target.value = "";
						if (files.length > 0) {
							onFiles(files);
						}
					}}
				/>
				<textarea
					ref={input}
					className="composer-input"
					rows={1}
					value={draft}
					placeholder="Type, or drop in a file"
					aria-label="Message to the tutor"
					onChange={(event) => setDraft(event.target.value)}
					onKeyDown={onKeyDown}
					// biome-ignore lint/a11y/noAutofocus: The composer is the one thing to type into; it takes focus when the chat opens so the learner can start typing at once.
					autoFocus={true}
				/>
				{voiceShell === undefined ? null : (
					<MicButton
						live={false}
						disabled={disabled || replying}
						onClick={turn.start}
					/>
				)}
				{replying ? (
					<button
						type="button"
						className="press-button press-quiet"
						onClick={onStop}
					>
						Stop
					</button>
				) : (
					<button type="submit" className="press-button" disabled={!canSend}>
						Send
					</button>
				)}
			</form>
		</div>
	);
}
