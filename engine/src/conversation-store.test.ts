import { afterEach, beforeEach, describe, expect, spyOn, test } from "bun:test";
import { mkdir, mkdtemp, readdir, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { conversationId, messageId } from "@flawlezz/protocol";
import {
	type ConversationStore,
	chatKey,
	folderConversationStore,
	isChatKey,
	memoryConversationStore,
	type SavedConversation,
} from "./conversation-store.ts";
import { defined } from "./test-support.ts";

const saved = (text: string): SavedConversation => ({
	conversation: {
		id: conversationId("main"),
		messages: [
			{
				id: messageId("m1"),
				role: "learner",
				status: "complete",
				parts: [{ kind: "text", text }],
			},
		],
	},
	transcript: [{ role: "user", content: text, timestamp: 1 }],
});

let dir: string;
let problems: ReturnType<typeof spyOn<Console, "error">>;

beforeEach(async () => {
	dir = await mkdtemp(join(tmpdir(), "flawlezz-conversations-"));
	problems = spyOn(console, "error").mockImplementation(() => undefined);
});

afterEach(async () => {
	problems.mockRestore();
	await rm(dir, { recursive: true, force: true });
});

describe("chat keys", () => {
	test("sort by time as text, also across a change in digit count", () => {
		const times = [5, 999, 1000, 1_700_000_000_000, 99_999_999_999_999];
		const keys = times.map(chatKey);
		expect([...keys].reverse().sort((a, b) => (a < b ? -1 : 1))).toEqual(keys);
		expect(keys.every(isChatKey)).toBe(true);
	});

	test("lesson ids and near misses are not chat keys", () => {
		for (const key of [
			"lesson-1",
			"chat-1",
			"chat-0000000000000001",
			"chat-00000000000000a",
			"xchat-000000000000001",
		]) {
			expect(isChatKey(key)).toBe(false);
		}
	});
});

/** What every store must do, whether it keeps files or memory. */
function contract(name: string, make: () => ConversationStore) {
	describe(name, () => {
		test("an empty store has nothing", async () => {
			const store = make();
			expect(await store.load("chat-000000000000001")).toBe(undefined);
			expect(await store.chatKeys()).toEqual([]);
			expect(await store.lastChat(chatKey(Date.now()))).toBe(undefined);
		});

		test("loads what it saved, unicode and all", async () => {
			const store = make();
			const value = saved("naïve 日本語 🙂 ‮ right to left \u0000");
			await store.save("lesson-1", value);
			expect(await store.load("lesson-1")).toEqual(value);
		});

		test("a later save replaces the earlier one", async () => {
			const store = make();
			await store.save("lesson-1", saved("first"));
			await store.save("lesson-1", saved("second"));
			expect(await store.load("lesson-1")).toEqual(saved("second"));
		});

		test("a saved value is copied, so changing it afterwards changes nothing", async () => {
			const store = make();
			const value = saved("kept");
			await store.save("lesson-1", value);
			(value.transcript as unknown[]).push("changed later");
			expect(await store.load("lesson-1")).toEqual(saved("kept"));
		});

		test("lists only main chats, oldest first", async () => {
			const store = make();
			await store.save(chatKey(300), saved("c"));
			await store.save("lesson-abc", saved("lesson"));
			await store.save(chatKey(100), saved("a"));
			await store.save(chatKey(200), saved("b"));
			expect(await store.chatKeys()).toEqual([
				chatKey(100),
				chatKey(200),
				chatKey(300),
			]);
		});

		test("the last chat is the newest strictly before the given one", async () => {
			const store = make();
			await store.save(chatKey(100), saved("a"));
			await store.save(chatKey(200), saved("b"));
			await store.save(chatKey(300), saved("c"));
			await store.save("lesson-zzz", saved("lesson"));
			expect(await store.lastChat(chatKey(300))).toEqual(saved("b"));
			expect(await store.lastChat(chatKey(250))).toEqual(saved("b"));
			expect(await store.lastChat(chatKey(100))).toBe(undefined);
			expect(await store.lastChat(chatKey(1000))).toEqual(saved("c"));
		});

		test("concurrent saves under different keys all land", async () => {
			const store = make();
			const keys = Array.from({ length: 20 }, (_, i) => chatKey(i + 1));
			await Promise.all(keys.map((key) => store.save(key, saved(key))));
			expect(await store.chatKeys()).toEqual(keys);
			for (const key of keys) {
				// biome-ignore lint/performance/noAwaitInLoops: each check reads its own key.
				expect(await store.load(key)).toEqual(saved(key));
			}
		});
	});
}

contract("memory conversation store", memoryConversationStore);
contract("folder conversation store", () =>
	folderConversationStore(join(dir, "conversations")),
);

describe("folder conversation store on disk", () => {
	const keyed = (key: string) => join(dir, `${key}.json`);

	test("creates its folder on the first save", async () => {
		const folder = join(dir, "deep", "conversations");
		const store = folderConversationStore(folder);
		await store.save("lesson-1", saved("x"));
		expect(await readdir(folder)).toEqual(["lesson-1.json"]);
	});

	test("refuses keys that could leave its folder or are not plain names", async () => {
		const store = folderConversationStore(join(dir, "conversations"));
		for (const key of [
			"",
			"../escape",
			"a/b",
			"a\\b",
			"..",
			"lesson.1",
			"日本",
			"a".repeat(121),
		]) {
			// biome-ignore lint/performance/noAwaitInLoops: one key after another keeps failures readable.
			await expect(store.save(key, saved("x"))).rejects.toThrow(
				"unsafe conversation key",
			);
			await expect(store.load(key)).rejects.toThrow("unsafe conversation key");
		}
		expect(await readdir(dir)).toEqual([]);
	});

	test("concurrent saves to one key leave one whole conversation", async () => {
		const store = folderConversationStore(dir);
		const versions = Array.from({ length: 25 }, (_, i) =>
			saved(`version ${i} ${"x".repeat(i * 500)}`),
		);
		await Promise.all(versions.map((value) => store.save("lesson-1", value)));
		expect(versions).toContainEqual(defined(await store.load("lesson-1")));
		expect(await readdir(dir)).toEqual(["lesson-1.json"]);
	});

	test("a half written, empty or garbled file loads as nothing", async () => {
		const store = folderConversationStore(dir);
		const full = JSON.stringify(saved("whole"));
		await writeFile(keyed("lesson-half"), full.slice(0, full.length / 2));
		await writeFile(keyed("lesson-empty"), "");
		await writeFile(keyed("lesson-garbled"), "\u0000\u0001");
		expect(await store.load("lesson-half")).toBe(undefined);
		expect(await store.load("lesson-empty")).toBe(undefined);
		expect(await store.load("lesson-garbled")).toBe(undefined);
	});

	test("JSON that is not a saved conversation loads as nothing", async () => {
		const store = folderConversationStore(dir);
		const shapes = [
			null,
			42,
			"text",
			[],
			{},
			{ conversation: {} },
			{ transcript: [] },
			// Has both keys, yet reading its messages would throw.
			{ conversation: null, transcript: null },
			{ conversation: {}, transcript: [] },
			{ conversation: { id: "main", messages: "no" }, transcript: [] },
			{ conversation: { id: "main", messages: [] }, transcript: {} },
		];
		for (const [i, shape] of shapes.entries()) {
			// biome-ignore lint/performance/noAwaitInLoops: one shape after another keeps failures readable.
			await writeFile(keyed(`lesson-${i}`), JSON.stringify(shape));
			expect(await store.load(`lesson-${i}`)).toBe(undefined);
		}
	});

	test("lists chats among other files, temporary files and folders", async () => {
		const store = folderConversationStore(dir);
		await store.save(chatKey(2), saved("b"));
		await writeFile(keyed(chatKey(1)), JSON.stringify(saved("a")));
		await writeFile(`${keyed(chatKey(3))}.99.uuid.tmp`, "{half");
		await writeFile(join(dir, `${chatKey(4)}.txt`), "notes");
		await writeFile(join(dir, ".DS_Store"), "");
		await mkdir(join(dir, "folder.json"));
		expect(await store.chatKeys()).toEqual([chatKey(1), chatKey(2)]);
	});

	test("a missing folder reads as empty, and a file in its place too", async () => {
		expect(
			await folderConversationStore(join(dir, "missing")).chatKeys(),
		).toEqual([]);
		await writeFile(join(dir, "file"), "x");
		expect(await folderConversationStore(join(dir, "file")).chatKeys()).toEqual(
			[],
		);
	});

	test("a second store on the same folder reads what the first saved, as after a restart", async () => {
		await folderConversationStore(dir).save(chatKey(7), saved("before"));
		const reopened = folderConversationStore(dir);
		expect(await reopened.chatKeys()).toEqual([chatKey(7)]);
		expect(await reopened.load(chatKey(7))).toEqual(saved("before"));
	});
});
