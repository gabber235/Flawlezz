import { describe, expect, test } from "bun:test";
import {
	conversationId,
	emptyConversation,
	messageId,
} from "@flawlezz/protocol";
import { viewAfter, type ConversationView } from "./use-conversation.ts";

const id = conversationId("main");
const reply = messageId("r1");
const start: ConversationView = {
	conversation: emptyConversation(id),
	connection: "connected",
};

describe("viewAfter", () => {
	test("remembers why a reply failed", () => {
		const view = [
			{
				type: "message-added",
				message: { id: reply, role: "tutor", status: "streaming", parts: [] },
			} as const,
			{
				type: "message-dropped",
				messageId: reply,
				reason: "failed",
				detail: "No connection to the AI.",
			} as const,
		].reduce(viewAfter, start);

		expect(view.failure).toBe("No connection to the AI.");
	});

	test("a stopped reply is not a failure", () => {
		const view = [
			{
				type: "message-added",
				message: { id: reply, role: "tutor", status: "streaming", parts: [] },
			} as const,
			{ type: "message-dropped", messageId: reply, reason: "stopped" } as const,
		].reduce(viewAfter, start);

		expect(view.failure).toBeUndefined();
	});

	test("the failure clears as soon as the conversation moves on", () => {
		const failed: ConversationView = { ...start, failure: "boom" };
		const view = viewAfter(failed, {
			type: "message-added",
			message: {
				id: messageId("m2"),
				role: "learner",
				status: "complete",
				parts: [{ kind: "text", text: "again" }],
			},
		});

		expect(view.failure).toBeUndefined();
	});
});
