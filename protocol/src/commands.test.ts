import { describe, expect, test } from "bun:test";
import { type Command, deviceFrom, parseCommand } from "./commands.ts";
import {
	conversationId,
	factId,
	lessonId,
	materialId,
	teachingId,
} from "./ids.ts";
import { searchEngineIds } from "./setup.ts";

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

/** One valid command of every type, as a screen would send it. */
const valid: { [Type in Command["type"]]: Extract<Command, { type: Type }> } = {
	say: { type: "say", conversationId: main, text: "héllo 你好 🙂" },
	stop: { type: "stop", conversationId: main },
	"sign-in": { type: "sign-in", provider: "openrouter", method: "key" },
	"answer-sign-in": { type: "answer-sign-in", text: "" },
	"cancel-sign-in": { type: "cancel-sign-in" },
	disconnect: { type: "disconnect", provider: "openrouter" },
	"choose-model": {
		type: "choose-model",
		provider: "openrouter",
		model: "x/y",
	},
	answer: {
		type: "answer",
		conversationId: main,
		ask: "q1",
		text: "",
		dontKnow: true,
	},
	"retry-reading": { type: "retry-reading", material: materialId("m1") },
	"remove-material": { type: "remove-material", material: materialId("m1") },
	"report-visual": {
		type: "report-visual",
		conversationId: main,
		name: "plot",
		problem: "blank",
	},
	"forget-fact": { type: "forget-fact", fact: factId("f1") },
	"undo-teaching": { type: "undo-teaching", change: teachingId("t1") },
	"choose-search": { type: "choose-search", engine: "auto" },
	"set-search-key": { type: "set-search-key", engine: "brave", key: "k" },
	"forget-search-key": { type: "forget-search-key", engine: "exa" },
	hear: { type: "hear", conversationId: main, words: "" },
	"stop-hearing": { type: "stop-hearing", conversationId: main, send: false },
	"draft-answer": {
		type: "draft-answer",
		conversationId: main,
		ask: "q1",
		text: "",
	},
	"send-queued": { type: "send-queued", conversationId: main },
	"drop-queued": { type: "drop-queued", conversationId: main },
	"reset-background-model": { type: "reset-background-model" },
	"turn-on-code": { type: "turn-on-code" },
	"turn-off-code": { type: "turn-off-code" },
	"clear-code-languages": { type: "clear-code-languages" },
	"run-code": {
		type: "run-code",
		conversationId: main,
		workspace: "w",
		mode: "check",
		files: { "main.py": "print(1)", "src/ü.py": "" },
	},
	"send-pad": {
		type: "send-pad",
		conversationId: main,
		pad: "p",
		lines: ["x^2", ""],
		handwriting: {
			drawing: { strokes: [{ pen: "marker", points: [0, 0, 0.5] }] },
			png: "AAAA",
		},
	},
	"stop-lesson": { type: "stop-lesson", lesson: lessonId("l1") },
	"resume-lesson": { type: "resume-lesson", lesson: lessonId("l1") },
};

describe("parseCommand on every command", () => {
	test.each(Object.values(valid))(
		"accepts $type and it survives the wire",
		(command) => {
			const sent: unknown = JSON.parse(JSON.stringify(command));
			expect(parseCommand(sent)).toEqual({ ok: true, command });
		},
	);

	test.each(Object.values(valid))(
		"refuses $type with a field it does not have, naming the field",
		(command) => {
			expect(parseCommand({ ...command, extra: 1 })).toEqual({
				ok: false,
				error: { code: "invalid-command", message: "/extra: is not allowed" },
			});
		},
	);

	test.each(
		Object.values(valid).flatMap((command) =>
			Object.keys(command)
				.filter((key) => key !== "type")
				.map((key) => [command.type, key] as const),
		),
	)("refuses %s without %s", (type, key) => {
		const { [key]: _, ...rest } = valid[type] as Record<string, unknown>;
		const optional = ["dontKnow", "role", "handwriting"].includes(key);
		const result = parseCommand(rest);
		expect(result.ok).toBe(optional);
		if (!result.ok) {
			expect(result.error.message).toContain(key);
		}
	});

	test.each([
		["a number type", { type: 5 }, "unknown command type 5"],
		["no type", { conversationId: "main" }, "unknown command type null"],
		["null", null, "unknown command type null"],
		["an array", [], "unknown command type null"],
		[
			"a type from Object's prototype",
			{ type: "toString" },
			'unknown command type "toString"',
		],
		["__proto__", { type: "__proto__" }, 'unknown command type "__proto__"'],
		["the wrong case", { type: "SAY" }, 'unknown command type "SAY"'],
	])("refuses %s as an unknown type", (_name, input, message) => {
		expect(parseCommand(input)).toEqual({
			ok: false,
			error: { code: "invalid-command", message },
		});
	});

	test.each([
		[
			"a blank conversation",
			{ ...valid.stop, conversationId: "" },
			"/conversationId",
		],
		["a number for text", { ...valid.say, text: 1 }, "/text"],
		[
			"a long material id",
			{ ...valid["retry-reading"], material: "m".repeat(101) },
			"/material",
		],
		[
			"an unknown search engine",
			{ ...valid["choose-search"], engine: "google" },
			"/engine",
		],
		[
			"auto as a key's engine",
			{ ...valid["set-search-key"], engine: "auto" },
			"/engine",
		],
		["a blank search key", { ...valid["set-search-key"], key: " \t" }, "/key"],
		["a string for send", { ...valid["stop-hearing"], send: "yes" }, "/send"],
		["an unknown run mode", { ...valid["run-code"], mode: "debug" }, "/mode"],
		[
			"a file that is not text",
			{ ...valid["run-code"], files: { "a.py": 1 } },
			"/files",
		],
		[
			"a file with no name",
			{ ...valid["run-code"], files: { "": "x" } },
			"/files",
		],
		[
			"a file name too long",
			{ ...valid["run-code"], files: { ["a".repeat(201)]: "x" } },
			"/files",
		],
		[
			"too many pad lines",
			{ ...valid["send-pad"], lines: new Array(61).fill("") },
			"/lines",
		],
		[
			"handwriting without strokes",
			{ ...valid["send-pad"], handwriting: { drawing: { strokes: [] } } },
			"/handwriting/drawing/strokes",
		],
		[
			"a stroke under one point",
			{
				...valid["send-pad"],
				handwriting: { drawing: { strokes: [{ pen: "ink", points: [1, 2] }] } },
			},
			"/points",
		],
		[
			"an unknown pen",
			{
				...valid["send-pad"],
				handwriting: {
					drawing: { strokes: [{ pen: "brush", points: [1, 2, 3] }] },
				},
			},
			"/pen",
		],
		[
			"a png that is not base64",
			{
				...valid["send-pad"],
				handwriting: { ...valid["send-pad"].handwriting, png: "<svg>" },
			},
			"/handwriting/png",
		],
		[
			"a blank png",
			{
				...valid["send-pad"],
				handwriting: { ...valid["send-pad"].handwriting, png: "" },
			},
			"/handwriting/png",
		],
		[
			"a long visual name",
			{ ...valid["report-visual"], name: "n".repeat(41) },
			"/name",
		],
		["a blank problem", { ...valid["report-visual"], problem: "" }, "/problem"],
		[
			"a long sign in answer",
			{ ...valid["answer-sign-in"], text: "k".repeat(4097) },
			"/text",
		],
		[
			"a long heard turn",
			{ ...valid.hear, words: "w".repeat(20_001) },
			"/words",
		],
	])("refuses %s, naming where", (_name, input, where) => {
		const result = parseCommand(input);
		expect(result.ok).toBe(false);
		expect(result.ok ? "" : result.error.message).toContain(where);
	});

	test("accepts input at its limits", () => {
		for (const input of [
			{ ...valid["retry-reading"], material: "m".repeat(100) },
			{ ...valid["run-code"], files: { ["a".repeat(200)]: "x" } },
			{ ...valid["run-code"], files: {} },
			{ ...valid["send-pad"], lines: new Array(60).fill("") },
			{ ...valid.hear, words: "w".repeat(20_000) },
			{ ...valid.say, text: `${String.fromCodePoint(0xa0)}x` },
		]) {
			expect(parseCommand(input).ok).toBe(true);
		}
	});

	test("every search engine can be chosen and keyed", () => {
		for (const engine of searchEngineIds) {
			expect(parseCommand({ type: "choose-search", engine }).ok).toBe(true);
			expect(parseCommand({ type: "forget-search-key", engine }).ok).toBe(true);
		}
	});
});

describe("deviceFrom", () => {
	test("only the exact phone header is the phone", () => {
		expect(deviceFrom("phone")).toBe("phone");
		for (const header of ["Phone", " phone", "mac", "", null, undefined]) {
			expect(deviceFrom(header)).toBe("mac");
		}
	});
});
