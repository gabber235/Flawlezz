import { describe, expect, test } from "bun:test";
import {
	conversationId,
	factId,
	lessonId,
	mainConversation,
	materialId,
	messageId,
	regionId,
	teachingId,
	unitId,
} from "./ids.ts";

describe("ids", () => {
	test("naming a value keeps it exactly, so ids survive the wire as plain strings", () => {
		for (const make of [
			conversationId,
			messageId,
			materialId,
			unitId,
			regionId,
			lessonId,
			factId,
			teachingId,
		]) {
			for (const value of ["", "a", "lesson-1/../x", "🙂 ü", " padded "]) {
				const id: string = make(value);
				expect(id).toBe(value);
				expect(JSON.parse(JSON.stringify({ id }))).toEqual({ id: value });
			}
		}
	});

	test("the main conversation is main", () => {
		expect(mainConversation).toBe(conversationId("main"));
	});
});
