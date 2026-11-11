import type { SearchEngineId } from "@flawlezz/protocol";
import { readJson, writeFileAtomic } from "./files.ts";

/** Choices the learner made that are not secret. Secrets live in the keychain. */
export interface Settings {
  /** The connected AI provider and the tutor's model on it. */
  readonly ai?: { readonly provider: string; readonly model?: string };
  /** A random UUID for this installation, which some sign ins (ChatGPT) send to the provider. */
  readonly deviceId?: string;
  /** How the tutor searches the web; missing means auto. */
  readonly search?: { readonly chosen: "auto" | SearchEngineId };
}

export interface SettingsStore {
  /** Missing or unreadable settings read as empty: the app starts fresh instead of failing. */
  read(): Promise<Settings>;
  write(settings: Settings): Promise<void>;
}

/** Settings in a JSON file, written atomically. */
export function fileSettings(path: string): SettingsStore {
  return {
    async read() {
      const settings = await readJson(path);
      return settings && typeof settings === "object" ? (settings as Settings) : {};
    },
    write: (settings) => writeFileAtomic(path, `${JSON.stringify(settings, null, 2)}\n`),
  };
}

/** Settings kept in memory, for tests. */
export function memorySettings(initial: Settings = {}): SettingsStore & { readonly current: () => Settings } {
  let settings = initial;
  return {
    current: () => settings,
    read: async () => settings,
    write: async (next) => void (settings = next),
  };
}
