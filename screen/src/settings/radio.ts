import type { KeyboardEvent } from "react";

/** How far each arrow key moves through the choices. */
const arrowSteps = new Map([
	["ArrowDown", 1],
	["ArrowRight", 1],
	["ArrowUp", -1],
	["ArrowLeft", -1],
]);

/**
 * Arrow keys for a group of `role="radio"` buttons: they move to the next or previous choice and
 * pick it, as native radios do. Put it on the radiogroup, and give only the chosen button tabIndex 0.
 */
export function radioKeys(event: KeyboardEvent<HTMLElement>): void {
	const step = arrowSteps.get(event.key);
	if (!step) {
		return;
	}
	const radios = [
		...event.currentTarget.querySelectorAll<HTMLButtonElement>(
			// biome-ignore lint/security/noSecrets: a CSS selector, not a secret
			'[role="radio"]:not(:disabled)',
		),
	];
	const at = radios.indexOf(document.activeElement as HTMLButtonElement);
	if (at < 0) {
		return;
	}
	const next = radios[(at + step + radios.length) % radios.length];
	if (!next) {
		return;
	}
	event.preventDefault();
	next.focus();
	next.click();
}
