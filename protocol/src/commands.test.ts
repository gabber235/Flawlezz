import { describe, expect, test } from "bun:test";
import { parseCommand } from "./commands.ts";
import { conversationId } from "./ids.ts";

const main = conversationId("main");

describe("parseCommand", () => {
	test("accepts a say command", () => {
		expect(
			parseCommand({ type: "say", conversationId: "main", text: "hello" }),
		).toEqual({
			ok: true,
			command: { type: "say", conversationId: main, text: "hello" },
		});
	});

	test("accepts a stop command", () => {
		expect(parseCommand({ type: "stop", conversationId: "main" })).toEqual({
			ok: true,
			command: { type: "stop", conversationId: main },
		});
	});

	test("accepts the sign in commands", () => {
		for (const input of [
			{ type: "sign-in", provider: "openrouter", method: "account" },
			{ type: "sign-in", provider: "amazon-bedrock", method: "key" },
			{ type: "answer-sign-in", text: "sk-or-v1-abc" },
			{ type: "answer-sign-in", text: "" },
			{ type: "cancel-sign-in" },
			{ type: "disconnect", provider: "openrouter" },
			{
				type: "choose-model",
				provider: "openrouter",
				model: "anthropic/claude-sonnet-5.5",
			},
			{
				type: "choose-model",
				provider: "groq",
				model: "openai/gpt-oss-20b",
				role: "background",
			},
			{
				type: "choose-model",
				provider: "openrouter",
				model: "anthropic/claude-sonnet-5.5",
				role: "tutor",
			},
		]) {
			expect(parseCommand(input)).toEqual({
				ok: true,
				command: input as never,
			});
		}
	});

	test("explains a bad command against the command it meant to be", () => {
		expect(parseCommand({ type: "answer-sign-in", text: 7 })).toEqual({
			ok: false,
			error: {
				code: "invalid-command",
				message: expect.stringContaining("/text"),
			},
		});
		expect(parseCommand({ type: "explode" })).toEqual({
			ok: false,
			error: {
				code: "invalid-command",
				message: 'unknown command type "explode"',
			},
		});
	});

	test.each([
		["an unknown type", { type: "explode", conversationId: "main" }],
		["a missing conversation", { type: "say", text: "hello" }],
		["blank text", { type: "say", conversationId: "main", text: "   " }],
		["a non object", "say hello"],
		["extra fields", { type: "stop", conversationId: "main", force: true }],
		["a blank provider", { type: "sign-in", provider: "", method: "key" }],
		[
			"a blank model",
			{ type: "choose-model", provider: "openrouter", model: "" },
		],
		[
			"an unknown model role",
			{
				type: "choose-model",
				provider: "openrouter",
				model: "tutor",
				role: "reader",
			},
		],
		[
			"an unknown sign in method",
			{ type: "sign-in", provider: "openrouter", method: "fax" },
		],
	])("rejects %s", (_name, input) => {
		expect(parseCommand(input).ok).toBe(false);
	});
});
