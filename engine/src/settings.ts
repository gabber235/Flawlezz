import { mkdir, rename, writeFile } from "node:fs/promises";
import { dirname } from "node:path";

/** Choices the learner made that are not secret. Secrets live in the keychain. */
export interface Settings {
  /** The connected AI provider and the tutor's model on it. */
  readonly ai?: { readonly provider: string; readonly model?: string };
  /** A random UUID for this installation, which some sign ins (ChatGPT) send to the provider. */
  readonly deviceId?: string;
}

export interface SettingsStore {
  /** Missing or unreadable settings read as empty: the app starts fresh instead of failing. */
  read(): Promise<Settings>;
  write(settings: Settings): Promise<void>;
}

/** Settings in a JSON file. Writes go to a temporary file first, so a crash never leaves half a file. */
export function fileSettings(path: string): SettingsStore {
  return {
    async read() {
      const file = Bun.file(path);
      if (!(await file.exists())) return {};
      try {
        const settings: unknown = await file.json();
        return settings && typeof settings === "object" ? (settings as Settings) : {};
      } catch (error) {
        console.error(`settings at ${path} are unreadable; starting fresh:`, error);
        return {};
      }
    },
    async write(settings) {
      await mkdir(dirname(path), { recursive: true });
      const temporary = `${path}.${process.pid}.tmp`;
      await writeFile(temporary, `${JSON.stringify(settings, null, 2)}\n`);
      await rename(temporary, path);
    },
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
