import { useEffect, type RefObject } from "react";

/** While `open`, closes on Escape or a press outside `inside`. */
export function useDismiss(
	open: boolean,
	close: () => void,
	inside: RefObject<HTMLElement | null>,
) {
	useEffect(() => {
		if (!open) {
			return;
		}
		const dismiss = (event: Event) => {
			if (
				event instanceof KeyboardEvent
					? event.key === "Escape"
					: !inside.current?.contains(event.target as Node)
			) {
				close();
			}
		};
		document.addEventListener("pointerdown", dismiss);
		document.addEventListener("keydown", dismiss);
		return () => {
			document.removeEventListener("pointerdown", dismiss);
			document.removeEventListener("keydown", dismiss);
		};
	}, [open, close, inside]);
}
