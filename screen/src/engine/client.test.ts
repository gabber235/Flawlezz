import { afterEach, beforeEach, describe, expect, jest, test } from "bun:test";
import {
	type ConversationEvent,
	conversationId,
	emptyConversation,
	type Setup,
} from "@flawlezz/protocol";
import { type Connection, engineClient } from "./client.ts";

/** An EventSource the test drives by hand; every one opened is kept, newest last. */
class FakeSource {
	static opened: FakeSource[] = [];
	onopen: (() => void) | null = null;
	onmessage: ((message: { data: string }) => void) | null = null;
	onerror: (() => void) | null = null;
	closed: boolean;
	readonly url: URL;

	constructor(url: URL) {
		this.url = url;
		this.closed = false;
		FakeSource.opened.push(this);
	}
	close() {
		this.closed = true;
	}
	open() {
		if (!this.closed) {
			this.onopen?.();
		}
	}
	send(data: unknown) {
		if (!this.closed) {
			this.onmessage?.({
				data: typeof data === "string" ? data : JSON.stringify(data),
			});
		}
	}
	fail() {
		if (!this.closed) {
			this.onerror?.();
		}
	}
}

const latest = () => {
	const source = FakeSource.opened.at(-1);
	if (!source) {
		throw new Error("no stream was opened");
	}
	return source;
};

const realEventSource = globalThis.EventSource;
const realFetch = globalThis.fetch;
const engineUrl = "http://engine.test";
const client = engineClient({ url: engineUrl, token: "t0ken" });
const main = conversationId("main");
const snapshot: ConversationEvent = {
	type: "snapshot",
	conversation: emptyConversation(main),
};

beforeEach(() => {
	FakeSource.opened = [];
	globalThis.EventSource = FakeSource as unknown as typeof EventSource;
	jest.useFakeTimers();
});

afterEach(() => {
	jest.useRealTimers();
	globalThis.EventSource = realEventSource;
	globalThis.fetch = realFetch;
});

function watch() {
	const events: ConversationEvent[] = [];
	const connections: Connection[] = [];
	const stop = client.watchConversation(
		main,
		(event) => events.push(event),
		(connection) => connections.push(connection),
	);
	return { events, connections, stop };
}

describe("following a stream", () => {
	test("opens the conversation's stream with the token in the address", () => {
		const { stop } = watch();
		const { url } = latest();
		expect(url.origin + url.pathname).toBe(
			"http://engine.test/conversations/main/events",
		);
		expect(url.searchParams.get("token")).toBe("t0ken");
		stop();
	});

	test("escapes a conversation id that is not safe in a path", () => {
		const stop = client.watchConversation(
			conversationId("a/b c?"),
			() => undefined,
			() => undefined,
		);
		expect(latest().url.pathname).toBe("/conversations/a%2Fb%20c%3F/events");
		stop();
	});

	test("reports connecting, then connected, and hands over each event in order", () => {
		const { events, connections, stop } = watch();
		expect(connections).toEqual(["connecting"]);
		latest().open();
		latest().send(snapshot);
		latest().send({ type: "message-completed", messageId: "m1" });
		expect(connections).toEqual(["connecting", "connected"]);
		expect(events.map((event) => event.type)).toEqual([
			"snapshot",
			"message-completed",
		]);
		stop();
	});

	test("setup, library and chats streams hand over what their events carry", () => {
		const setup = { providers: [] } as unknown as Setup;
		const seen: unknown[] = [];
		const stops = [
			client.watchSetup(
				(value) => seen.push(value),
				() => undefined,
			),
			client.watchLibrary(
				(value) => seen.push(value),
				() => undefined,
			),
			client.watchChats(
				(value) => seen.push(value),
				() => undefined,
			),
		];
		const [setupSource, librarySource, chatsSource] = FakeSource.opened;
		expect(FakeSource.opened.map((source) => source.url.pathname)).toEqual([
			"/setup/events",
			"/library/events",
			"/chats/events",
		]);
		setupSource?.send({ type: "setup", setup });
		librarySource?.send({ type: "library", library: { units: [] } });
		chatsSource?.send({ type: "chats", chats: [] });
		expect(seen).toEqual([setup, { units: [] }, []]);
		for (const stop of stops) {
			stop();
		}
	});
});

describe("reconnecting", () => {
	test("opens the stream again after a drop, waiting longer each time up to five seconds", () => {
		const { connections, stop } = watch();
		const waits: number[] = [];
		for (let drop = 0; drop < 7; drop++) {
			const before = FakeSource.opened.length;
			latest().fail();
			let waited = 0;
			while (FakeSource.opened.length === before) {
				jest.advanceTimersByTime(50);
				waited += 50;
			}
			waits.push(waited);
		}
		expect(waits).toEqual([250, 500, 1000, 2000, 5000, 5000, 5000]);
		expect(connections.at(-1)).toBe("reconnecting");
		expect(
			FakeSource.opened.slice(0, -1).every((source) => source.closed),
		).toBe(true);
		stop();
	});

	test("an event after reconnecting resets the wait to the shortest", () => {
		const { stop } = watch();
		latest().fail();
		jest.advanceTimersByTime(250);
		latest().fail();
		jest.advanceTimersByTime(500);
		latest().open();
		latest().send(snapshot);
		const before = FakeSource.opened.length;
		latest().fail();
		jest.advanceTimersByTime(250);
		expect(FakeSource.opened.length).toBe(before + 1);
		stop();
	});

	test("the fresh stream starts with a snapshot and the old stream says nothing more", () => {
		const { events, connections, stop } = watch();
		const first = latest();
		first.open();
		first.send(snapshot);
		first.fail();
		expect(connections.at(-1)).toBe("reconnecting");
		jest.advanceTimersByTime(250);
		const second = latest();
		expect(second).not.toBe(first);
		// A late event from the dropped stream must not slip in after the drop.
		first.send({ type: "message-completed", messageId: "late" });
		second.open();
		second.send(snapshot);
		expect(events.map((event) => event.type)).toEqual(["snapshot", "snapshot"]);
		expect(connections.at(-1)).toBe("connected");
		stop();
	});

	test("stopping while a reconnect waits cancels it", () => {
		const { stop } = watch();
		latest().fail();
		stop();
		jest.advanceTimersByTime(10_000);
		expect(FakeSource.opened).toHaveLength(1);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("stopping closes the stream, and nothing reopens it", () => {
		const { connections, stop } = watch();
		latest().open();
		stop();
		expect(latest().closed).toBe(true);
		jest.advanceTimersByTime(10_000);
		expect(FakeSource.opened).toHaveLength(1);
		expect(connections).toEqual(["connecting", "connected"]);
	});

	test("an error the closed stream still reports after stopping does not reconnect", () => {
		const { stop } = watch();
		const source = latest();
		const report = source.onerror;
		stop();
		report?.();
		jest.advanceTimersByTime(10_000);
		expect(FakeSource.opened).toHaveLength(1);
	});

	test("stopping twice is harmless", () => {
		const { stop } = watch();
		stop();
		expect(() => stop()).not.toThrow();
	});
});

describe("sending", () => {
	const calls: { url: string; init: RequestInit }[] = [];
	const answer = (response: Response | Error) => {
		calls.length = 0;
		globalThis.fetch = ((url: string, init: RequestInit) => {
			calls.push({ url, init });
			return response instanceof Error
				? Promise.reject(response)
				: Promise.resolve(response);
		}) as typeof fetch;
	};
	const command = { type: "stop", conversationId: main } as const;

	test("posts the command with the token and the device", async () => {
		answer(Response.json({ ok: true }));
		expect(
			await engineClient(
				{ url: "http://engine.test", token: "t0ken" },
				"phone",
			).send(command),
		).toEqual({ ok: true });
		const [call] = calls;
		expect(call?.url).toBe("http://engine.test/commands");
		expect(call?.init.method).toBe("POST");
		expect(call?.init.headers).toMatchObject({
			authorization: "Bearer t0ken",
			"x-flawlezz-device": "phone",
			"content-type": "application/json",
		});
		expect(JSON.parse(call?.init.body as string)).toEqual(command);
	});

	test("passes on why the engine refused", async () => {
		const error = { code: "invalid-command", message: "no such chat" } as const;
		answer(Response.json({ error }, { status: 400 }));
		expect(await client.send(command)).toEqual({ ok: false, error });
	});

	test("an engine that answers an error without a body is unreachable, with its status", async () => {
		answer(new Response("Bad gateway", { status: 502 }));
		expect(await client.send(command)).toEqual({
			ok: false,
			error: { code: "unreachable", message: "engine answered 502" },
		});
	});

	test("a network failure is unreachable, with its message", async () => {
		answer(new TypeError("Load failed"));
		expect(await client.send(command)).toEqual({
			ok: false,
			error: { code: "unreachable", message: "Load failed" },
		});
	});

	test("an accepted command without a JSON body is still accepted", async () => {
		answer(new Response(null, { status: 204 }));
		expect(await client.send(command)).toEqual({ ok: true });
	});

	test("adding material names the file, escaped, and falls back to plain bytes", async () => {
		answer(Response.json({ material: "mat1" }));
		const file = new File(["%PDF"], "Notes week 1/2 é.pdf");
		expect(await client.addMaterial(conversationId("a b"), file)).toEqual({
			ok: true,
			material: "mat1" as never,
		});
		const [call] = calls;
		expect(call?.url).toBe(`${engineUrl}/materials?conversation=a%20b`);
		expect(call?.init.headers).toMatchObject({
			"content-type": "application/octet-stream",
			"x-file-name": encodeURIComponent("Notes week 1/2 é.pdf"),
		});
		expect(call?.init.body).toBe(file);
	});

	test("adding material sends the file's own type when it has one", async () => {
		answer(Response.json({ material: "mat1" }));
		await client.addMaterial(
			main,
			new File(["x"], "a.png", { type: "image/png" }),
		);
		expect(calls[0]?.init.headers).toMatchObject({
			"content-type": "image/png",
		});
	});
});
