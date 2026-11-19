import { describe, expect, test } from "bun:test";
import {
	applyEvent,
	type Conversation,
	type ConversationEvent,
	conversationId,
	type Message,
	messageId,
} from "@flawlezz/protocol";
import { ConversationLog } from "./conversation-log.ts";

const main = conversationId("main");

const message = (
	id: string,
	status: Message["status"] = "complete",
	text = id,
): Message => ({
	id: messageId(id),
	role: "tutor",
	status,
	parts: [{ kind: "text", text }],
});

/** Builds a screen's view the way a screen does: from the events it was sent. */
const replay = (events: readonly ConversationEvent[]) =>
	events.reduce<Conversation | undefined>(
		(state, event) => applyEvent(state ?? { id: main, messages: [] }, event),
		undefined,
	);

describe("ConversationLog", () => {
	test("starts empty without a saved conversation", () => {
		expect(new ConversationLog(main).state).toEqual({
			id: main,
			messages: [],
		});
	});

	test("starts from a saved conversation, without replies that were still streaming", () => {
		const log = new ConversationLog(main, {
			id: conversationId("old id"),
			messages: [
				message("a"),
				message("b", "streaming"),
				message("c", "complete", "ünïcödé 🙂"),
			],
			listening: { words: "half heard", sums: [] },
		} as Conversation);
		expect(log.state).toEqual({
			id: main,
			messages: [message("a"), message("c", "complete", "ünïcödé 🙂")],
		});
	});

	test("a saved conversation with no messages starts empty", () => {
		expect(new ConversationLog(main, { id: main, messages: [] }).state).toEqual(
			{ id: main, messages: [] },
		);
	});

	test("a subscriber gets a snapshot, then every event, and its view matches the log", () => {
		const log = new ConversationLog(main, {
			id: main,
			messages: [message("old")],
		});
		const seen: ConversationEvent[] = [];
		log.subscribe((event) => seen.push(event));
		log.publish({
			type: "message-added",
			message: message("new", "streaming", ""),
		});
		log.publish({
			type: "text-appended",
			messageId: messageId("new"),
			text: "Hal",
		});
		log.publish({
			type: "text-appended",
			messageId: messageId("new"),
			text: "lo 👋",
		});
		log.publish({ type: "message-completed", messageId: messageId("new") });
		expect(seen[0]).toEqual({
			type: "snapshot",
			conversation: { id: main, messages: [message("old")] },
		});
		expect(seen.map((e) => e.type)).toEqual([
			"snapshot",
			"message-added",
			"text-appended",
			"text-appended",
			"message-completed",
		]);
		expect(replay(seen)).toEqual(log.state);
		expect(log.state.messages.at(-1)).toEqual(
			message("new", "complete", "Hallo 👋"),
		);
	});

	test("publishing never changes an earlier state", () => {
		const log = new ConversationLog(main);
		const before = log.state;
		log.publish({ type: "message-added", message: message("a") });
		expect(before).toEqual({ id: main, messages: [] });
		expect(log.state).not.toBe(before);
	});

	test("a late subscriber's snapshot holds what was published before", () => {
		const log = new ConversationLog(main);
		log.publish({ type: "message-added", message: message("a") });
		const seen: ConversationEvent[] = [];
		log.subscribe((event) => seen.push(event));
		expect(seen).toEqual([{ type: "snapshot", conversation: log.state }]);
	});

	test("unsubscribing stops the events, and only for that subscriber", () => {
		const log = new ConversationLog(main);
		const first: ConversationEvent[] = [];
		const second: ConversationEvent[] = [];
		const stop = log.subscribe((event) => first.push(event));
		log.subscribe((event) => second.push(event));
		stop();
		stop();
		log.publish({ type: "message-added", message: message("a") });
		expect(first.map((e) => e.type)).toEqual(["snapshot"]);
		expect(second.map((e) => e.type)).toEqual(["snapshot", "message-added"]);
	});

	test("the same function subscribed twice is one subscriber", () => {
		const log = new ConversationLog(main);
		const seen: ConversationEvent[] = [];
		const listener = (event: ConversationEvent) => seen.push(event);
		log.subscribe(listener);
		log.subscribe(listener);
		log.publish({ type: "message-added", message: message("a") });
		expect(seen.map((e) => e.type)).toEqual([
			"snapshot",
			"snapshot",
			"message-added",
		]);
	});

	test("a screen subscribed while an event fans out sees that event once", () => {
		const log = new ConversationLog(main);
		const late: ConversationEvent[] = [];
		let subscribed = false;
		log.subscribe((event) => {
			if (event.type === "text-appended" && !subscribed) {
				subscribed = true;
				log.subscribe((e) => late.push(e));
			}
		});
		log.publish({
			type: "message-added",
			message: message("m", "streaming", ""),
		});
		log.publish({
			type: "text-appended",
			messageId: messageId("m"),
			text: "once",
		});
		expect(late.map((e) => e.type)).toEqual(["snapshot"]);
		expect(replay(late)).toEqual(log.state);
	});

	test("a subscriber can unsubscribe itself while an event fans out", () => {
		const log = new ConversationLog(main);
		const others: ConversationEvent[] = [];
		const stop: () => void = log.subscribe((event) => {
			if (event.type === "message-added") {
				stop();
			}
		});
		log.subscribe((event) => others.push(event));
		log.publish({ type: "message-added", message: message("a") });
		log.publish({ type: "message-added", message: message("b") });
		expect(others.map((e) => e.type)).toEqual([
			"snapshot",
			"message-added",
			"message-added",
		]);
	});

	test("a subscriber removed by an earlier one during fan out gets no more events", () => {
		const log = new ConversationLog(main);
		const removed: ConversationEvent[] = [];
		let stopSecond = (): unknown => undefined;
		log.subscribe((event) => {
			if (event.type === "message-added") {
				stopSecond();
			}
		});
		stopSecond = log.subscribe((event) => removed.push(event));
		log.publish({ type: "message-added", message: message("a") });
		expect(removed.map((e) => e.type)).toEqual(["snapshot"]);
	});
});
