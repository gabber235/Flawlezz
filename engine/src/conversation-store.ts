import { readdir } from "node:fs/promises";
import { join } from "node:path";
import type { Conversation } from "@flawlezz/protocol";
import { readJson, writeFileAtomic } from "./files.ts";
import type { Message } from "./model.ts";

/** One conversation as saved: what screens show and what the model saw. */
export interface SavedConversation {
  readonly conversation: Conversation;
  readonly transcript: readonly Message[];
}

/**
 * Keeps conversations across restarts, by a key the engine picks: "chat-<time>" for each main
 * chat (one per opening of the app) and the conversation id for lessons.
 */
export interface ConversationStore {
  load(key: string): Promise<SavedConversation | undefined>;
  save(key: string, saved: SavedConversation): Promise<void>;
  /** The newest main chat saved before this one, if any. */
  lastChat(before: string): Promise<SavedConversation | undefined>;
}

const safeKey = /^[\w-]{1,120}$/;
const check = (key: string) => {
  if (!safeKey.test(key)) throw new Error(`unsafe conversation key ${JSON.stringify(key)}`);
  return key;
};

/** Main chat keys sort by time: the number has a fixed width. */
export const chatKey = (startedAt: number) => `chat-${String(startedAt).padStart(15, "0")}`;

/** A folder with one JSON file per conversation. */
export function folderConversationStore(dir: string): ConversationStore {
  const path = (key: string) => join(dir, `${check(key)}.json`);
  const read = async (key: string) => {
    const saved = await readJson(path(key));
    return saved && typeof saved === "object" && "conversation" in saved && "transcript" in saved ? (saved as SavedConversation) : undefined;
  };
  return {
    load: read,
    save: (key, saved) => writeFileAtomic(path(key), JSON.stringify(saved)),
    async lastChat(before) {
      const names = await readdir(dir).catch(() => [] as string[]);
      const earlier = names
        .filter((name) => name.startsWith("chat-") && name.endsWith(".json"))
        .map((name) => name.slice(0, -".json".length))
        .filter((key) => key < before)
        .sort();
      const last = earlier.at(-1);
      return last ? read(last) : undefined;
    },
  };
}

export function memoryConversationStore(): ConversationStore & { readonly saved: Map<string, SavedConversation> } {
  const saved = new Map<string, SavedConversation>();
  return {
    saved,
    load: async (key) => saved.get(key),
    save: async (key, value) => void saved.set(key, structuredClone(value)),
    lastChat: async (before) => {
      const last = [...saved.keys()].filter((key) => key.startsWith("chat-") && key < before).sort().at(-1);
      return last ? saved.get(last) : undefined;
    },
  };
}
