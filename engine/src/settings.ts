import type { SearchEngineId } from "@flawlezz/protocol";
import { readJson, writeFileAtomic } from "./files.ts";

/** The AI providers signed in to, in the order they were connected, and the tutor's model on one of them. */
export interface SavedAi {
	readonly providers: readonly string[];
	readonly model?: { readonly provider: string; readonly id: string };
	/** The learner's pick for background work; missing means the default. */
	readonly background?: { readonly provider: string; readonly id: string };
}

/** Choices the learner made that are not secret. Secrets live in the keychain. */
export interface Settings {
	/** Older settings saved `{ provider, model }` for one provider; ai-setup reads both. */
	readonly ai?: SavedAi | undefined;
	/** A random UUID for this installation, which some sign ins (ChatGPT) send to the provider. */
	readonly deviceId?: string;
	/** How the tutor searches the web; missing means auto. */
	readonly search?: { readonly chosen: "auto" | SearchEngineId };
}

export interface SettingsStore {
	/** Missing or unreadable settings read as empty: the app starts fresh instead of failing. */
	read: () => Promise<Settings>;
	write: (settings: Settings) => Promise<void>;
}

/** Settings in a JSON file, written atomically. */
export function fileSettings(path: string): SettingsStore {
	return {
		async read() {
			const settings = await readJson(path);
			return settings && typeof settings === "object"
				? (settings as Settings)
				: {};
		},
		write: (settings) =>
			writeFileAtomic(path, `${JSON.stringify(settings, null, 2)}\n`),
	};
}

/** Settings kept in memory, for tests. */
export function memorySettings(
	initial: Settings = {},
): SettingsStore & { readonly current: () => Settings } {
	let settings = initial;
	return {
		current: () => settings,
		read: async () => settings,
		write: (next) => {
			settings = next;
			return Promise.resolve();
		},
	};
}
