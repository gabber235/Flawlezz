import { afterEach, describe, expect, test } from "bun:test";
import {
	type ConversationEvent,
	conversationId,
	type Message,
	messageId,
	type Setup,
} from "@flawlezz/protocol";
import { act } from "react";
import { useSetup } from "../connect/use-setup.ts";
import type { ConnectionListener, EngineClient } from "../engine/client.ts";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import { useConversation } from "./use-conversation.ts";

afterEach(cleanup);

const main = conversationId("main");
const said = (id: string, text: string): Message => ({
	id: messageId(id),
	role: "learner",
	status: "complete",
	parts: [{ kind: "text", text }],
});
const snapshot = (...messages: Message[]): ConversationEvent => ({
	type: "snapshot",
	conversation: { id: main, messages },
});

/** A client whose streams the test feeds by hand. */
function fakeClient() {
	let conversation:
		| {
				onEvent: (event: ConversationEvent) => void;
				onConnection: ConnectionListener;
		  }
		| undefined;
	let setup:
		| { onSetup: (setup: Setup) => void; onConnection: ConnectionListener }
		| undefined;
	const stops: string[] = [];
	const client = {
		watchConversation: (
			_id: unknown,
			onEvent: (event: ConversationEvent) => void,
			onConnection: ConnectionListener,
		) => {
			conversation = { onEvent, onConnection };
			onConnection("connecting");
			return () => {
				stops.push("conversation");
				conversation = undefined;
			};
		},
		watchSetup: (
			onSetup: (setup: Setup) => void,
			onConnection: ConnectionListener,
		) => {
			setup = { onSetup, onConnection };
			return () => {
				stops.push("setup");
				setup = undefined;
			};
		},
	} as unknown as EngineClient;
	return {
		client,
		stops,
		event: (event: ConversationEvent) =>
			act(() => conversation?.onEvent(event)),
		connection: (connection: Parameters<ConnectionListener>[0]) =>
			act(() => {
				conversation?.onConnection(connection);
				setup?.onConnection(connection);
			}),
		setup: (value: Setup) => act(() => setup?.onSetup(value)),
		watching: () => conversation !== undefined,
	};
}

describe("useConversation", () => {
	test("starts empty and connecting, then shows the snapshot and what follows", async () => {
		const engine = fakeClient();
		const hook = await renderHook(() => useConversation(engine.client, main));
		expect(hook.result().connection).toBe("connecting");
		expect(hook.result().conversation.messages).toEqual([]);
		await engine.connection("connected");
		await engine.event(snapshot(said("m1", "hi")));
		await engine.event({ type: "message-added", message: said("m2", "two") });
		expect(hook.result().connection).toBe("connected");
		expect(
			hook.result().conversation.messages.map((message) => message.id),
		).toEqual([messageId("m1"), messageId("m2")]);
	});

	test("keeps what it showed while reconnecting, and the fresh snapshot replaces it", async () => {
		const engine = fakeClient();
		const hook = await renderHook(() => useConversation(engine.client, main));
		await engine.event(snapshot(said("m1", "hi")));
		await engine.event({
			type: "message-dropped",
			messageId: messageId("m1"),
			reason: "failed",
			detail: "No connection to the AI.",
		});
		await engine.connection("reconnecting");
		expect(hook.result().connection).toBe("reconnecting");
		expect(hook.result().failure).toBe("No connection to the AI.");
		await engine.connection("connected");
		await engine.event(snapshot(said("m1", "hi"), said("m3", "again")));
		expect(hook.result().failure).toBeUndefined();
		expect(hook.result().conversation.messages).toHaveLength(2);
	});

	test("events about messages it never had change nothing", async () => {
		const engine = fakeClient();
		const hook = await renderHook(() => useConversation(engine.client, main));
		await engine.event(snapshot(said("m1", "hi")));
		const before = hook.result().conversation;
		await engine.event({
			type: "text-appended",
			messageId: messageId("gone"),
			text: "late",
		});
		await engine.event({
			type: "message-completed",
			messageId: messageId("gone"),
		});
		expect(hook.result().conversation).toEqual(before);
	});

	test("stops following when it leaves, and later events go nowhere", async () => {
		const engine = fakeClient();
		const hook = await renderHook(() => useConversation(engine.client, main));
		await hook.unmount();
		expect(engine.stops).toEqual(["conversation"]);
		expect(engine.watching()).toBe(false);
	});
});

describe("useSetup", () => {
	test("has no setup until the engine sends one, and follows the connection", async () => {
		const engine = fakeClient();
		const hook = await renderHook(() => useSetup(engine.client));
		expect(hook.result()).toEqual({ connection: "connecting" });
		const setup = { ai: {} } as unknown as Setup;
		await engine.setup(setup);
		await engine.connection("reconnecting");
		expect(hook.result()).toEqual({ setup, connection: "reconnecting" });
		await hook.unmount();
		expect(engine.stops).toEqual(["setup"]);
	});
});
