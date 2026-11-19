import { readdir } from "node:fs/promises";
import { join } from "node:path";
import type { Conversation } from "@flawlezz/protocol";
import { readJson, writeFileAtomic } from "./files.ts";
import type { Message } from "./model.ts";

const chatKeyPattern = /^chat-\d{15}$/;

const safeKey = /^[\w-]{1,120}$/;
const check = (key: string) => {
	if (!safeKey.test(key)) {
		throw new Error(`unsafe conversation key ${JSON.stringify(key)}`);
	}
	return key;
};

/** Keys in code unit order, the order chat keys are written to sort in. */
const byKey = (a: string, b: string) => {
	if (a === b) {
		return 0;
	}
	return a < b ? -1 : 1;
};

/** Whether a file holds a saved conversation, deep enough that reading its messages cannot throw. */
const isSaved = (saved: unknown): saved is SavedConversation => {
	if (!saved || typeof saved !== "object") {
		return false;
	}
	const { conversation, transcript } = saved as Record<string, unknown>;
	return (
		typeof conversation === "object" &&
		conversation !== null &&
		"messages" in conversation &&
		Array.isArray(conversation.messages) &&
		Array.isArray(transcript)
	);
};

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
	load: (key: string) => Promise<SavedConversation | undefined>;
	save: (key: string, saved: SavedConversation) => Promise<void>;
	/** The newest main chat saved before this one, if any. */
	lastChat: (before: string) => Promise<SavedConversation | undefined>;
	/** The keys of every main chat saved, oldest first. */
	chatKeys: () => Promise<readonly string[]>;
}

/** Whether `key` names a main chat. */
export const isChatKey = (key: string) => chatKeyPattern.test(key);

/** Main chat keys sort by time: the number has a fixed width. */
export const chatKey = (startedAt: number) =>
	`chat-${String(startedAt).padStart(15, "0")}`;

/** A folder with one JSON file per conversation. */
export function folderConversationStore(dir: string): ConversationStore {
	const path = (key: string) => join(dir, `${check(key)}.json`);
	const read = async (key: string) => {
		const saved = await readJson(path(key));
		return isSaved(saved) ? saved : undefined;
	};
	const chatKeys = async () => {
		const names = await readdir(dir).catch(() => [] as string[]);
		return names
			.filter((name) => name.endsWith(".json"))
			.map((name) => name.slice(0, -".json".length))
			.filter(isChatKey)
			.sort();
	};
	return {
		load: read,
		save: async (key, saved) => {
			await writeFileAtomic(path(key), JSON.stringify(saved));
		},
		async lastChat(before) {
			const last = (await chatKeys()).filter((key) => key < before).at(-1);
			return last ? read(last) : undefined;
		},
		chatKeys,
	};
}

export function memoryConversationStore(): ConversationStore & {
	readonly saved: Map<string, SavedConversation>;
} {
	const saved = new Map<string, SavedConversation>();
	return {
		saved,
		load: async (key) => saved.get(key),
		save: (key, value) => {
			saved.set(key, structuredClone(value));
			return Promise.resolve();
		},
		lastChat: (before) => {
			const last = [...saved.keys()]
				.filter((key) => isChatKey(key) && key < before)
				.sort(byKey)
				.at(-1);
			return Promise.resolve(last ? saved.get(last) : undefined);
		},
		chatKeys: async () => [...saved.keys()].filter(isChatKey).sort(byKey),
	};
}
