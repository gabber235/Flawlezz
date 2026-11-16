import { describe, expect, test } from "bun:test";
import {
	conversationId,
	emptyConversation,
	messageId,
	type ConversationEvent,
	type Library,
	type Setup,
} from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { forgetSeen, remembered, remembering } from "./remember.ts";
import { noop } from "../noop.ts";

const main = conversationId("main");

/** A Storage that lives in memory. */
function memoryStorage(): Storage {
	const items = new Map<string, string>();
	return {
		get length() {
			return items.size;
		},
		clear: () => items.clear(),
		getItem: (key) => items.get(key) ?? null,
		key: (index) => [...items.keys()][index] ?? null,
		removeItem: (key) => {
			items.delete(key);
		},
		setItem: (key, value) => {
			items.set(key, value);
		},
	};
}

/** A live client whose streams the test drives by hand. */
function liveClient() {
	const conversations: ((event: ConversationEvent) => void)[] = [];
	let setup: ((setup: Setup) => void) | undefined;
	let library: ((library: Library) => void) | undefined;
	const client: EngineClient = {
		watchConversation: (_id, onEvent) => {
			conversations.push(onEvent);
			return noop;
		},
		watchSetup: (onSetup) => {
			setup = onSetup;
			return noop;
		},
		watchLibrary: (onLibrary) => {
			library = onLibrary;
			return noop;
		},
		watchChats: () => noop,
		send: async () => ({ ok: true }),
		addMaterial: async () => ({ ok: true, material: "m" as never }),
	};
	return {
		client,
		conversation: (event: ConversationEvent) => {
			for (const f of conversations) {
				f(event);
			}
		},
		setup: (s: Setup) => {
			if (!setup) {
				throw new Error("nothing watches the setup yet");
			}
			setup(s);
		},
		library: (l: Library) => {
			if (!library) {
				throw new Error("nothing watches the library yet");
			}
			library(l);
		},
	};
}

/** What the phone remembers, or a failure when it remembers nothing. */
function recalled(storage: Storage): EngineClient {
	const client = remembered(storage);
	if (!client) {
		throw new Error("the phone remembers nothing");
	}
	return client;
}

const someSetup = { ai: { connected: [] } } as unknown as Setup;
const someLibrary = {
	materials: [],
	units: [],
	regions: [],
	aside: [],
	knowledge: {},
	lessons: [],
	facts: [],
	teaching: [],
} as Library;

describe("remembering on the phone", () => {
	test("nothing seen yet means nothing to show", () => {
		expect(remembered(memoryStorage())).toBeUndefined();
	});

	test("what the phone last saw is there to show while the Mac is away, and nothing can be sent", async () => {
		const storage = memoryStorage();
		const live = liveClient();
		const client = remembering(live.client, storage);
		client.watchSetup(noop, noop);
		client.watchLibrary(noop, noop);
		client.watchConversation(main, noop, noop);
		live.setup(someSetup);
		live.library(someLibrary);
		live.conversation({
			type: "snapshot",
			conversation: emptyConversation(main),
		});
		live.conversation({
			type: "message-added",
			message: {
				id: messageId("m1"),
				role: "learner",
				status: "complete",
				parts: [{ kind: "text", text: "on the bus" }],
			},
		});

		const offline = recalled(storage);
		const seen: unknown[] = [];
		offline.watchSetup((setup) => seen.push(setup), noop);
		offline.watchLibrary((library) => seen.push(library), noop);
		offline.watchConversation(main, (event) => seen.push(event), noop);

		expect(seen[0]).toEqual(someSetup);
		expect(seen[1]).toEqual(someLibrary);
		const snapshot = seen[2] as Extract<
			ConversationEvent,
			{ type: "snapshot" }
		>;
		expect(snapshot.type).toBe("snapshot");
		expect(snapshot.conversation.messages.map((m) => m.parts)).toEqual([
			[{ kind: "text", text: "on the bus" }],
		]);

		const sent = await offline.send({
			type: "say",
			conversationId: main,
			text: "hello?",
		});
		expect(sent).toMatchObject({ ok: false, error: { code: "unreachable" } });
	});

	test("a reply still streaming when the Mac went away is not kept half written", () => {
		const storage = memoryStorage();
		const live = liveClient();
		const client = remembering(live.client, storage);
		client.watchSetup(noop, noop);
		client.watchConversation(main, noop, noop);
		live.setup(someSetup);
		live.conversation({
			type: "snapshot",
			conversation: emptyConversation(main),
		});
		live.conversation({
			type: "message-added",
			message: {
				id: messageId("r1"),
				role: "tutor",
				status: "streaming",
				parts: [],
			},
		});
		live.conversation({
			type: "text-appended",
			messageId: messageId("r1"),
			text: "Half a sen",
		});

		const events: ConversationEvent[] = [];
		recalled(storage).watchConversation(
			main,
			(event) => events.push(event),
			noop,
		);
		expect(
			(events[0] as Extract<ConversationEvent, { type: "snapshot" }>)
				.conversation.messages,
		).toEqual([]);
	});

	test("unpairing forgets everything kept, and nothing else", () => {
		const storage = memoryStorage();
		storage.setItem("other", "stays");
		const live = liveClient();
		remembering(live.client, storage).watchSetup(noop, noop);
		live.setup(someSetup);

		forgetSeen(storage);
		expect(remembered(storage)).toBeUndefined();
		expect(storage.getItem("other")).toBe("stays");
	});
});
