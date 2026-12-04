import { useEffect, useRef, useState } from "react";
import type { AnswerDraft, HeardAnswer } from "@flawlezz/protocol";
import type { LockedAnswer } from "./TutorText.tsx";

/** Typing is saved once the learner pauses this long, in milliseconds. */
export const draftPause = 400;

/** What a question card holds before it is locked: the box's text, or a said "I don't know". */
export interface ShownDraft {
	readonly text: string;
	readonly dontKnow: boolean;
}

/**
 * What the card holds: while they talk what is heard, else (and when nothing is heard yet) what
 * was typed or kept. A said "I don't know", heard now or kept when they stopped, empties the box
 * and marks the button; Lock in then locks it. Typing replaces it.
 */
export function shownDraft(
	heard: HeardAnswer | undefined,
	typed: string,
	unsure: boolean,
): ShownDraft {
	if (heard?.dontKnow) {
		return { text: "", dontKnow: true };
	}
	if (heard?.draft !== undefined) {
		return { text: heard.draft, dontKnow: false };
	}
	return { text: typed, dontKnow: unsure };
}

/** What Lock in locks for what the card holds; nothing while the box is empty. */
export function lockedBy(shown: ShownDraft): LockedAnswer | undefined {
	if (shown.dontKnow) {
		return { text: "", dontKnow: true };
	}
	const text = shown.text.trim();
	return text ? { text } : undefined;
}

/**
 * The card's own copy of its saved draft, which typing changes at once and saves after a pause.
 * The engine owns the draft: the copy follows it, except for an echo of typing it already shows.
 */
export function useTypedDraft(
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
