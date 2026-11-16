import { describe, expect, test } from "bun:test";
import {
	conversationId,
	messageId,
	type Conversation,
	type Message,
} from "@flawlezz/protocol";
import { asks, openAsk } from "./asks.ts";

const tutor = (
	id: string,
	text: string,
	status: Message["status"] = "complete",
): Message => ({
	id: messageId(id),
	role: "tutor",
	status,
	parts: [{ kind: "text", text }],
});
const conversation = (...messages: Message[]): Conversation => ({
	id: conversationId("main"),
	messages,
});

describe("asks", () => {
	test("reads each ask block's name, kind and question, and whether it was answered", () => {
		const chat = conversation(
			tutor(
				"m1",
				// biome-ignore lint/security/noSecrets: ask block markup, not a secret.
				':::ask[1 of 2]{#q1 answer=number}\nHow many?\n:::\n:::ask{#q2 answer="long"}\nWhy?\n:::',
			),
			{
				id: messageId("m2"),
				role: "learner",
				status: "complete",
				parts: [{ kind: "answer", ask: "q1", text: "2" }],
			},
		);
		expect(asks(chat)).toEqual([
			{
				id: "q1",
				kind: "number",
				question: "How many?",
				complete: true,
				answered: true,
			},
			{
				id: "q2",
				kind: "long",
				question: "Why?",
				complete: true,
				answered: false,
			},
		]);
	});

	test("a block still arriving is asked but takes no answer yet", () => {
		const chat = conversation(
			// biome-ignore lint/security/noSecrets: ask block markup, not a secret.
			tutor("m1", ":::ask{#q1}\nOld?\n:::"),
			tutor("m2", ":::ask{#q2}\nHow ma", "streaming"),
		);
		expect(
			asks(chat).map((ask) => [ask.id, ask.kind, ask.question, ask.complete]),
		).toEqual([
			["q1", "text", "Old?", true],
			["q2", "text", "How ma", false],
		]);
		expect(openAsk(chat)?.id).toBe("q1");
	});

	test("the open card is the newest unanswered one", () => {
		expect(
			openAsk(
				conversation(
					// biome-ignore lint/security/noSecrets: ask block markup, not a secret.
					tutor("m1", ":::ask{#q1}\nA?\n:::"),
					// biome-ignore lint/security/noSecrets: ask block markup, not a secret.
					tutor("m2", ":::ask{#q2}\nB?\n:::"),
				),
			)?.id,
		).toBe("q2");
		expect(
			openAsk(conversation(tutor("m1", "No questions here."))),
		).toBeUndefined();
	});
});
