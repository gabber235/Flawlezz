import {
	useEffect,
	useId,
	useLayoutEffect,
	useRef,
	useState,
	type ReactNode,
	type RefObject,
	type SubmitEvent,
} from "react";
import type { AnswerDraft, HeardAnswer, Verdict } from "@flawlezz/protocol";
import { Burst } from "../juice/Burst.tsx";
import { juice, useJuiceOnArrival } from "../juice/juice.ts";
import type { LockedAnswer } from "./TutorText.tsx";

interface AskCardProps {
	/** The question, as the tutor wrote it (its label and text). */
	readonly children?: ReactNode;
	readonly kind: AnswerKind;
	/** The locked answer, once given. */
	readonly answer?: LockedAnswer | undefined;
	/** Locks an answer in. Absent while the tutor is replying or for older questions. */
	readonly onAnswer?: ((answer: LockedAnswer) => Promise<boolean>) | undefined;
	/** While the learner talks with this card open: what their words make of the answer. */
	readonly heard?: HeardAnswer;
	/** The draft the engine keeps for this card: typed or said, or a said "I don't know". */
	readonly saved?: AnswerDraft | undefined;
	/** Saves what the learner types, so it outlasts a restart and shows on their other device. */
	readonly onDraft?: (text: string) => void;
}

/** Typing is saved once the learner pauses this long, in milliseconds. */
const draftPause = 400;

/** The answer once locked in, with the tutor's verdict when it has one. */
function LockedAnswerView({
	answer,
	verdictArrived,
}: {
	answer: LockedAnswer;
	verdictArrived: boolean;
}) {
	return (
		// biome-ignore lint/a11y/useSemanticElements: the learner's locked answer shown as a card, not a set of form controls, which a fieldset is for
		<div
			className="ask-locked"
			role="group"
			aria-label="Your locked answer"
			data-verdict={answer.verdict}
		>
			<span className="ask-lock" aria-hidden={true} />
			{answer.dontKnow ? (
				<span className="ask-unsure">Not sure yet, and that's fine</span>
			) : (
				<span className="ask-answer">{answer.text}</span>
			)}
			{answer.verdict === undefined ? null : (
				<VerdictMark verdict={answer.verdict} arrived={verdictArrived} />
			)}
		</div>
	);
}

const verdictWords: Readonly<Record<Verdict, string>> = {
	"spot-on": "Spot on",
	close: "Close",
};

/**
 * The tutor's verdict on the answer. Spot on is a medium moment (sparks, a chime), close a
 * small one. Read back from an earlier chat it just sits there.
 */
function VerdictMark({
	verdict,
	arrived,
}: {
	verdict: Verdict;
	arrived: boolean;
}) {
	return (
		<span
			className="ask-verdict"
			data-verdict={verdict}
			data-arrived={arrived || undefined}
		>
			{arrived &&
				verdict === "spot-on" &&
				juice.size("medium") === "medium" && <Burst size="medium" />}
			<svg viewBox="0 0 16 16" aria-hidden={true}>
				{verdict === "spot-on" ? (
					<path d="M3.5 8.5l3 3 6-7" />
				) : (
					<path d="M4 8h8" />
				)}
			</svg>
			{verdictWords[verdict]}
		</span>
	);
}

/** Says the card hears the learner's answer, or that it is locking what they said. */
function ListeningNote({ locking }: { locking: boolean }) {
	return (
		<p
			className="ask-listening"
			role="status"
			data-locking={locking || undefined}
		>
			<span className="ask-listening-dot" aria-hidden={true} />
			{locking ? "Locking in" : "Listening for your answer"}
		</p>
	);
}

/** The answer box: a number field, or a written answer that grows with its text. */
function AnswerField({
	kind,
	box,
	field,
	draft,
	open,
	hearing,
	heardDraft,
	onType,
}: {
	kind: AnswerKind;
	box: RefObject<HTMLTextAreaElement | null>;
	field: string;
	draft: string;
	open: boolean;
	hearing: boolean;
	heardDraft: boolean;
	onType: (text: string) => void;
}) {
	if (kind === "number") {
		return (
			<input
				id={field}
				className="field ask-field"
				data-heard={(heardDraft && open) || undefined}
				value={draft}
				disabled={!open}
				readOnly={hearing}
				inputMode="decimal"
				autoComplete="off"
				onChange={(event) => onType(event.target.value)}
				placeholder="A number"
			/>
		);
	}
	return (
		<textarea
			ref={box}
			id={field}
			className="field ask-field"
			data-heard={(heardDraft && open) || undefined}
			rows={kind === "long" ? 3 : 1}
			onKeyDown={(event) => {
				// A short answer locks on Enter, as it did in a one line box.
				if (kind === "text" && event.key === "Enter" && !event.shiftKey) {
					event.preventDefault();
					event.currentTarget.form?.requestSubmit();
				}
			}}
			value={draft}
			disabled={!open}
			readOnly={hearing}
			onChange={(event) => onType(event.target.value)}
			placeholder={
				kind === "long" ? "Your answer, in your own words" : "Your answer"
			}
		/>
	);
}

/**
 * What the card holds: while they talk what is heard, else (and when nothing is heard yet) what
 * was typed or kept. A said "I don't know", heard now or kept when they stopped, empties the box
 * and marks the button; Lock in then locks it. Typing replaces it.
 */
function shownDraft(
	heard: HeardAnswer | undefined,
	typed: string,
	unsure: boolean,
): { readonly text: string; readonly dontKnow: boolean } {
	if (heard?.dontKnow) {
		return { text: "", dontKnow: true };
	}
	if (heard?.draft !== undefined) {
		return { text: heard.draft, dontKnow: false };
	}
	return { text: typed, dontKnow: unsure };
}

/**
 * The card's own copy of its saved draft, which typing changes at once and saves after a pause.
 * The engine owns the draft: the copy follows it, except for an echo of typing it already shows.
 */
function useTypedDraft(
	saved: AnswerDraft | undefined,
	onDraft: ((text: string) => void) | undefined,
) {
	const savedText = saved?.text;
	const savedUnsure = saved?.dontKnow === true;
	const [typed, setTyped] = useState(savedText ?? "");
	const [unsure, setUnsure] = useState(savedUnsure);
	const sent = useRef<string>(undefined);
	useEffect(() => {
		if (savedUnsure || savedText !== sent.current) {
			setTyped(savedText ?? "");
			setUnsure(savedUnsure);
		}
	}, [savedText, savedUnsure]);
	const pause = useRef<ReturnType<typeof setTimeout>>(undefined);
	useEffect(() => () => clearTimeout(pause.current), []);
	const type = (text: string) => {
		setTyped(text);
		setUnsure(false);
		clearTimeout(pause.current);
		pause.current = setTimeout(() => {
			sent.current = text;
			onDraft?.(text);
		}, draftPause);
	};
	return { typed, unsure, type };
}

export type AnswerKind = "text" | "number" | "long";

/**
 * A question the tutor asked. The app owns the frame: the answer box, the lock that keeps an
 * answer once given, and an "I don't know" that is always there. The tutor owns the question.
 * The tutor's verdict, when the answer earned one, lands on the locked answer; the rest of
 * what it makes of the answer comes in its reply.
 */
export function AskCard({
	children,
	kind,
	answer,
	onAnswer,
	heard,
	saved,
	onDraft,
}: AskCardProps) {
	const { typed, unsure, type } = useTypedDraft(saved, onDraft);
	const shown = shownDraft(heard, typed, unsure);
	const draft = shown.text;
	const hearing = heard !== undefined;
	// A written answer grows with its text, so a long one said out loud stays readable. After every
	// render the box fits its text, which only the draft changes; fitting again changes nothing.
	const box = useRef<HTMLTextAreaElement>(null);
	useLayoutEffect(() => {
		const element = box.current;
		if (!element) {
			return;
		}
		element.style.height = "auto";
		element.style.height = `${element.scrollHeight + element.offsetHeight - element.clientHeight}px`;
	});
	const [locking, setLocking] = useState(false);
	const field = useId();
	// A lock they said closes the card like a press on Lock in, while the engine makes it.
	const open = !answer && onAnswer !== undefined && !locking && !heard?.locking;
	const verdictSize = answer?.verdict === "spot-on" ? "medium" : "small";
	const verdictArrived = useJuiceOnArrival(
		answer?.verdict !== undefined,
		verdictSize,
	);

	async function lock(next: LockedAnswer) {
		if (!onAnswer || locking) {
			return;
		}
		setLocking(true);
		// On success the answer arrives from the engine and replaces the form; on failure the form opens again.
		if (!(await onAnswer(next))) {
			setLocking(false);
		}
	}
	const submit = (event: SubmitEvent<HTMLFormElement>) => {
		event.preventDefault();
		if (shown.dontKnow) {
			lock({ text: "", dontKnow: true });
		} else if (draft.trim()) {
			lock({ text: draft.trim() });
		}
	};

	return (
		<div className="ask" data-locked={answer ? true : undefined}>
			{children}
			{answer ? (
				<LockedAnswerView answer={answer} verdictArrived={verdictArrived} />
			) : (
				<form className="ask-form" onSubmit={submit}>
					{hearing && onAnswer !== undefined && (open || heard.locking) ? (
						<ListeningNote locking={heard.locking === true} />
					) : null}
					<label className="sr-only" htmlFor={field}>
						Your answer
					</label>
					<AnswerField
						kind={kind}
						box={box}
						field={field}
						draft={draft}
						open={open}
						hearing={hearing}
						heardDraft={heard?.draft !== undefined}
						onType={type}
					/>
					<div className="ask-actions">
						<button
							className="press-button"
							type="submit"
							disabled={!(open && (shown.dontKnow || draft.trim()))}
						>
							Lock in
						</button>
						<button
							className="text-button ask-dont-know"
							type="button"
							disabled={!open}
							data-heard={(shown.dontKnow && open) || undefined}
							onClick={() => lock({ text: "", dontKnow: true })}
						>
							I don't know
						</button>
						{hearing && open ? (
							<span className="ask-say">or say “lock it in”</span>
						) : null}
					</div>
				</form>
			)}
		</div>
	);
}
