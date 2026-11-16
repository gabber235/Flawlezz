import { invoke, isTauri } from "@tauri-apps/api/core";
import { listen, type UnlistenFn } from "@tauri-apps/api/event";
import type { Listening } from "@flawlezz/protocol";
import { demoVoice } from "./demo.ts";
import { device } from "../phone/link.ts";

const tauriEvents = {
	"voice-heard": "heard",
	"voice-level": "level",
	"voice-download": "download",
	"voice-stopped": "stopped",
} as const;

const tauriVoice: VoiceShell = {
	recognizers: () => invoke<Recognizer[]>("voice_recognizers"),
	choose: (id) => invoke("voice_choose", { id }),
	download: (id) => invoke("voice_download", { id }),
	start: () => invoke("voice_start"),
	stop: () => invoke("voice_stop"),
	listen(onEvent) {
		let done = false;
		const unlisten: UnlistenFn[] = [];
		for (const [name, type] of Object.entries(tauriEvents)) {
			listen<object>(name, (event) =>
				onEvent({ ...event.payload, type } as VoiceEvent),
			).then((stop) => (done ? stop() : unlisten.push(stop)));
		}
		return () => {
			done = true;
			for (const stop of unlisten) {
				stop();
			}
		};
	},
};

function chooseVoice(): VoiceShell | undefined {
	if (isTauri()) {
		return device === "mac" ? tauriVoice : undefined;
	}
	const wantsDemo =
		import.meta.env?.DEV &&
		typeof location !== "undefined" &&
		new URLSearchParams(location.search).get("voice") === "demo";
	return wantsDemo ? demoVoice() : undefined;
}

/** A way to turn speech into words, as the shell offers it (docs/voice-contract.md). */
export interface Recognizer {
	readonly id: string;
	readonly name: string;
	/** One line on trade offs, for the learner. */
	readonly note: string;
	/** Runs on this computer at all. */
	readonly available: boolean;
	/** Can listen now; false while a model still needs downloading. */
	readonly ready: boolean;
	readonly downloadMb?: number;
	readonly chosen: boolean;
	/** Such as "English and Dutch". */
	readonly languages: string;
}

export type VoiceEvent =
	| { readonly type: "heard"; readonly text: string }
	| { readonly type: "level"; readonly level: number }
	| {
			readonly type: "download";
			readonly id: string;
			readonly doneMb: number;
			readonly totalMb: number;
	  }
	| { readonly type: "stopped"; readonly problem?: string };

export interface VoiceShell {
	recognizers: () => Promise<Recognizer[]>;
	choose: (id: string) => Promise<void>;
	/** Resolves when the download is done; progress arrives as `download` events. */
	download: (id: string) => Promise<void>;
	/** Listens with the chosen recognizer; the shell asks for the microphone the first time. */
	start: () => Promise<void>;
	stop: () => Promise<void>;
	/** Follows the shell's voice events until the returned function is called. */
	listen: (onEvent: (event: VoiceEvent) => void) => () => void;
	/** Only the development stand in has this: what to show while the engine refuses `hear`. */
	readonly standIn?: { listening: (words: string) => Listening };
}

/**
 * Voice as this page has it: the shell inside the Mac app (the phone has none yet); in a development browser with
 * `?voice=demo`, a scripted stand in; otherwise none, and nothing about voice shows.
 */
export const voiceShell: VoiceShell | undefined = chooseVoice();

/** A shell failure in words for the learner; Tauri commands reject with plain strings. */
export const voiceProblem = (error: unknown): string =>
	(error instanceof Error ? error.message : String(error)) ||
	"Voice stopped working.";
