import { useSyncExternalStore } from "react";
import { isTauri } from "@tauri-apps/api/core";
import { device } from "../phone/link.ts";
import { noop } from "../noop.ts";

interface TextSizeDeps {
	/** Zooms the window; may fail, and the size is still kept. */
	readonly apply: (size: TextSize) => Promise<void>;
	/** Where the size is kept on this device; absent or failing storage keeps the default. */
	readonly storage?: Pick<Storage, "getItem" | "setItem"> | undefined;
}

const sizeKey = "flawlezz.text-size";

function readSize(storage: TextSizeDeps["storage"]): TextSize {
	try {
		const saved = Number(storage?.getItem(sizeKey));
		return textSizes.find((size) => size === saved) ?? 1;
	} catch {
		return 1;
	}
}

function storageOrNothing(): Storage | undefined {
	try {
		return localStorage;
	} catch {
		return undefined;
	}
}

async function zoomWindow(size: TextSize) {
	const { getCurrentWebview } = await import("@tauri-apps/api/webview");
	await getCurrentWebview().setZoom(size);
}

/**
 * How big the app reads on this device. Sizes across the screen are written in pixels, so the
 * whole window zooms (text and layout together, like a browser's zoom) instead of the text alone.
 */
export const textSizes = [1, 1.15, 1.3, 1.5, 1.75] as const;

export type TextSize = (typeof textSizes)[number];

export type TextSizeStore = ReturnType<typeof createTextSize>;

export function createTextSize(deps: TextSizeDeps) {
	let size = readSize(deps.storage);
	const listeners = new Set<() => void>();
	const apply = () => {
		// A zoom that fails leaves the size kept all the same; see `apply`.
		deps.apply(size).catch(noop);
	};

	const set = (next: TextSize) => {
		if (next === size) {
			return;
		}
		size = next;
		try {
			deps.storage?.setItem(sizeKey, String(size));
		} catch {
			// Kept for this session only.
		}
		apply();
		for (const listener of listeners) {
			listener();
		}
	};
	/** One step bigger or smaller, stopping at either end. */
	const step = (by: 1 | -1) =>
		set(
			textSizes[
				Math.min(
					textSizes.length - 1,
					Math.max(0, textSizes.indexOf(size) + by),
				)
			] ?? size,
		);

	return {
		size: () => size,
		subscribe(listener: () => void) {
			listeners.add(listener);
			return () => listeners.delete(listener);
		},
		set,
		step,
		/** Zooms the window to the kept size, once at startup. */
		start: apply,
		/** Cmd or Ctrl with plus, minus, or zero, as in a browser. True when the key was one of them. */
		key(
			event: Pick<KeyboardEvent, "key" | "metaKey" | "ctrlKey" | "altKey">,
		): boolean {
			if (!(event.metaKey || event.ctrlKey) || event.altKey) {
				return false;
			}
			if (event.key === "=" || event.key === "+") {
				step(1);
			} else if (event.key === "-" || event.key === "_") {
				step(-1);
			} else if (event.key === "0") {
				set(1);
			} else {
				return false;
			}
			return true;
		},
	};
}

/** The Mac app's text size. A browser has its own zoom, and the phone follows the phone's text size. */
export const textSize: TextSizeStore | undefined =
	isTauri() && device === "mac"
		? createTextSize({ apply: zoomWindow, storage: storageOrNothing() })
		: undefined;

/** Zooms to the kept size and listens for the zoom keys. */
export function startTextSize(root: Pick<Window, "addEventListener">) {
	if (!textSize) {
		return;
	}
	textSize.start();
	root.addEventListener("keydown", (event) => {
		if (textSize.key(event)) {
			event.preventDefault();
		}
	});
}

export function useTextSize(): TextSize {
	return useSyncExternalStore(
		textSize?.subscribe ?? (() => noop),
		textSize?.size ?? (() => 1),
	);
}

/** A size as the learner reads it: "Normal" or a percentage. */
export const sizeName = (size: TextSize) =>
	size === 1 ? "Normal" : `${Math.round(size * 100)}%`;
