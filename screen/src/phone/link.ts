import { invoke, isTauri } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";
import type { Device } from "@flawlezz/protocol";
import { demoLink, demoPhones } from "./demo.ts";

const params = new URLSearchParams(
	typeof location === "undefined" ? "" : location.search,
);

/** Turns a Tauri event subscription into a plain unsubscribe function. */
function follow<T>(event: string, handler: (payload: T) => void): () => void {
	const unlisten = listen<T>(event, (message) => handler(message.payload));
	return () => {
		unlisten.then((stop) => stop());
	};
}

const tauriLink: PhoneLink = {
	state: () => invoke<LinkState>("link_state"),
	pair: (code) => invoke<LinkState>("link_pair", { code }),
	forget: () => invoke("link_forget"),
	retry: () => invoke("link_retry"),
	listen: (onState) => follow("link-state", onState),
	async scan() {
		const scanner = await import("@tauri-apps/plugin-barcode-scanner");
		const allowed =
			(await scanner.checkPermissions()) === "granted" ||
			(await scanner.requestPermissions()) === "granted";
		if (!allowed) {
			throw new Error(
				"Flawlezz may not use the camera. Allow it in Settings, or paste the code instead.",
			);
		}
		const scanned = await scanner
			.scan({ formats: [scanner.Format.QRCode], windowed: false })
			.catch(() => undefined);
		return scanned?.content;
	},
};

const tauriPhones: MacPhones = {
	offer: () => invoke<PhoneOffer>("phone_offer"),
	phones: () => invoke<PairedPhone[]>("phones"),
	forget: (id) => invoke("phone_forget", { id }),
	listen: (onPhones) => follow("phones", onPhones),
};

const demo = import.meta.env?.DEV && params.get("link") === "demo";

/** The shell's own inside the app, the stand in with `?link=demo` during development, or none. */
function shellOrStandIn<T>(shell: T, standIn: () => T): T | undefined {
	if (isTauri()) {
		return shell;
	}
	return demo ? standIn() : undefined;
}

/**
 * Which kind of screen this is. The phone pairs with a Mac and reaches its engine; the Mac runs
 * the engine. `?device=phone` shows the phone's screen in a browser, for development.
 */
export const device: Device =
	params.get("device") === "phone" ||
	(isTauri() && /iPhone|iPad|Android/i.test(navigator.userAgent))
		? "phone"
		: "mac";

/** Where the phone's link to the Mac stands (shell/src/link/phone.rs). */
export type LinkState =
	| { readonly state: "unpaired" }
	| { readonly state: "pairing" }
	| { readonly state: "connecting"; readonly mac: string }
	| {
			readonly state: "connected";
			readonly mac: string;
			readonly url: string;
			readonly token: string;
			readonly slow: boolean;
	  }
	| { readonly state: "away"; readonly mac: string }
	| {
			readonly state: "refused";
			readonly mac?: string | null;
			readonly reason: string;
	  };

/** The phone's link, as its shell offers it. */
export interface PhoneLink {
	state: () => Promise<LinkState>;
	/** Tries a pairing code; resolves with how it ended (connected, or refused with why). */
	pair: (code: string) => Promise<LinkState>;
	forget: () => Promise<void>;
	/** Tries an away Mac again now. */
	retry: () => Promise<void>;
	/** Follows every change until the returned function is called. */
	listen: (onState: (state: LinkState) => void) => () => void;
	/** Scans a pairing code with the camera; undefined when the learner backs out. Missing where there is no camera. */
	readonly scan?: () => Promise<string | undefined>;
}

/** A phone as the Mac lists it (shell/src/link/mac.rs). */
export interface PairedPhone {
	readonly id: string;
	readonly name: string;
	/** Seconds since 1970. */
	readonly pairedAt: number;
	readonly connected: boolean;
}

export interface PhoneOffer {
	/** The pairing code as text, for pasting. */
	readonly code: string;
	/** The same code as a QR picture, drawn in `currentColor`. */
	readonly svg: string;
	readonly expiresInSeconds: number;
}

/** The Mac's side: pairing codes and paired phones. */
export interface MacPhones {
	offer: () => Promise<PhoneOffer>;
	phones: () => Promise<PairedPhone[]>;
	forget: (id: string) => Promise<void>;
	listen: (onPhones: (phones: PairedPhone[]) => void) => () => void;
}

/** The phone's link: the shell's on a phone, a stand in with `?device=phone&link=demo` during development. */
export const phoneLink: PhoneLink | undefined =
	device === "phone" ? shellOrStandIn(tauriLink, demoLink) : undefined;

/** The Mac's phones: the shell's in the Mac app, a stand in with `?link=demo` during development. */
export const macPhones: MacPhones | undefined =
	device === "mac" ? shellOrStandIn(tauriPhones, demoPhones) : undefined;

/** A failed shell call in words for the learner. */
export const linkProblem = (error: unknown) =>
	error instanceof Error ? error.message : String(error);
