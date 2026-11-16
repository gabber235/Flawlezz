import { describe, expect, test } from "bun:test";
import {
	applyEvent,
	emptyConversation,
	type Conversation,
	type ConversationEvent,
} from "./conversation.ts";
import { conversationId, messageId } from "./ids.ts";

const main = conversationId("main");
const learnerId = messageId("m1");
const tutorId = messageId("m2");

function replay(
	events: ConversationEvent[],
	start: Conversation = emptyConversation(main),
): Conversation {
	return events.reduce(applyEvent, start);
}

describe("applyEvent", () => {
	test("builds a streamed tutor reply from added, appended and completed events", () => {
		const conversation = replay([
			{
				type: "message-added",
				message: {
					id: learnerId,
					role: "learner",
					status: "complete",
					parts: [{ kind: "text", text: "hi" }],
				},
			},
			{
				type: "message-added",
				message: { id: tutorId, role: "tutor", status: "streaming", parts: [] },
			},
			{ type: "text-appended", messageId: tutorId, text: "Hel" },
			{ type: "text-appended", messageId: tutorId, text: "lo!" },
			{ type: "message-completed", messageId: tutorId },
		]);

		expect(conversation.messages).toEqual([
			{
				id: learnerId,
				role: "learner",
				status: "complete",
				parts: [{ kind: "text", text: "hi" }],
			},
			{
				id: tutorId,
				role: "tutor",
				status: "complete",
				parts: [{ kind: "text", text: "Hello!" }],
			},
		]);
	});

	test("spoken words get their tidied form beside the words as heard", () => {
		const conversation = replay([
			{
				type: "message-added",
				message: {
					id: learnerId,
					role: "learner",
					status: "complete",
					parts: [
						{ kind: "text", text: "um so it's uh 81" },
						{ kind: "sums", sums: [] },
					],
				},
			},
			{ type: "text-tidied", messageId: learnerId, text: "So it's 81." },
		]);

		expect(conversation.messages[0]!.parts).toEqual([
			{ kind: "text", text: "um so it's uh 81", tidied: "So it's 81." },
			{ kind: "sums", sums: [] },
		]);
	});

	test("what was said with a locked answer gets its tidied form too", () => {
		const conversation = replay([
			{
				type: "message-added",
				message: {
					id: learnerId,
					role: "learner",
					status: "complete",
					parts: [
						{ kind: "answer", ask: "q1", text: "2", said: "um it's uh two" },
					],
				},
			},
			{ type: "text-tidied", messageId: learnerId, text: "It's two." },
		]);

		expect(conversation.messages[0]!.parts).toEqual([
			{
				kind: "answer",
				ask: "q1",
				text: "2",
				said: "um it's uh two",
				tidied: "It's two.",
			},
		]);
	});

	test("queued words and card drafts come and go", () => {
		const queued = { words: "maybe two", sums: [] };
		const filled = replay([
			{ type: "words-queued", queued },
			{ type: "answer-drafted", ask: "q1", draft: { text: "2" } },
		]);
		expect(filled).toMatchObject({
			queued,
			answerDrafts: { q1: { text: "2" } },
		});
		expect(
			replay(
				[{ type: "words-queued" }, { type: "answer-drafted", ask: "q1" }],
				filled,
			),
		).toEqual({ id: main, messages: [] });
	});

	test("a dropped reply disappears entirely, so a failed or stopped partial is never kept", () => {
		const conversation = replay([
			{
				type: "message-added",
				message: { id: tutorId, role: "tutor", status: "streaming", parts: [] },
			},
			{ type: "text-appended", messageId: tutorId, text: "half a sen" },
			{
				type: "message-dropped",
				messageId: tutorId,
				reason: "failed",
				detail: "network down",
			},
		]);

		expect(conversation.messages).toEqual([]);
	});

	test("a snapshot replaces whatever the receiver had, which makes reconnecting free", () => {
		const stale = replay([
			{
				type: "message-added",
				message: {
					id: learnerId,
					role: "learner",
					status: "complete",
					parts: [{ kind: "text", text: "old" }],
				},
			},
		]);
		const fresh: Conversation = { id: main, messages: [] };

		expect(
			applyEvent(stale, { type: "snapshot", conversation: fresh }),
		).toEqual(fresh);
	});

	test("does not mutate the conversation it is given", () => {
		const before = replay([
			{
				type: "message-added",
				message: { id: tutorId, role: "tutor", status: "streaming", parts: [] },
			},
		]);
		const copy = structuredClone(before);

		applyEvent(before, {
			type: "text-appended",
			messageId: tutorId,
			text: "x",
		});

		expect(before).toEqual(copy);
	});

	test("events for a message the receiver never saw are ignored instead of corrupting state", () => {
		const conversation = replay([
			{ type: "text-appended", messageId: tutorId, text: "lost" },
			{ type: "message-completed", messageId: tutorId },
		]);

		expect(conversation.messages).toEqual([]);
	});
});
