import { useCallback, useEffect, useState } from "react";

function prefersReducedMotion(): boolean {
	return (
		globalThis.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false
	);
}

/**
 * Fallback time (ms) before a closing visual unmounts if the CSS grid
 * transitionend event does not fire (for example when a frame drops or no
 * stylesheet runs). Matches `--visual-close-duration` in chat.css with a small
 * margin so a real transition finishes before the timer runs.
 */
export const visualCloseMs = 320;

export interface VisualPresence<T> {
	/** The visual currently mounted in the slot, including while it exits. */
	readonly rendered: T | undefined;
	/** True while the last visual stays mounted to play its close transition. */
	readonly closing: boolean;
	/** Unmounts a closing visual as soon as its CSS transition finishes. */
	readonly finishClosing: () => void;
}

/**
 * Keeps the last shown visual mounted through its exit transition so the split
 * can close smoothly before unmounting it. Reopening mid exit cancels the
 * unmount; switching directly between two visuals swaps immediately; reduced
 * motion unmounts with no exit delay.
 */
export function useVisualPresence<T>(
	shown: T | undefined,
	closeMs = visualCloseMs,
): VisualPresence<T> {
	const [retained, setRetained] = useState<T | undefined>(shown);
	const reduced = prefersReducedMotion();

	if (shown !== undefined) {
		if (retained !== shown) {
			setRetained(shown);
		}
	} else if (reduced && retained !== undefined) {
		setRetained(undefined);
	}

	const closing = shown === undefined && retained !== undefined && !reduced;
	const rendered = shown ?? (closing ? retained : undefined);

	useEffect(() => {
		if (!closing) {
			return;
		}
		const timer = setTimeout(() => setRetained(undefined), closeMs);
		return () => clearTimeout(timer);
	}, [closing, closeMs]);

	const finishClosing = useCallback(() => {
		setRetained((current) => (shown === undefined ? undefined : current));
	}, [shown]);

	return { rendered, closing, finishClosing };
}

/** True when a CSS transitionend event belongs to the conversation split track itself. */
export function isVisualTrackTransition(event: {
	readonly target: unknown;
	readonly currentTarget: unknown;
	readonly propertyName: string;
}): boolean {
	return (
		event.target === event.currentTarget &&
		(event.propertyName === "grid-template-columns" ||
			event.propertyName === "grid-template-rows")
	);
}
