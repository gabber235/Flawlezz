import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { mkdtemp, readdir, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { gunzipSync } from "node:zlib";
import type { AssistantMessageEvent } from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import { mainConversation } from "@flawlezz/protocol";
import { folderJournal, journaledModel } from "./journal.ts";
import type { AssistantMessage, TutorModel } from "./model.ts";
import { memoryJournal } from "./test-support.ts";

/** A model's stream that gives `events` and ends. */
async function* streamed<T>(...events: T[]): AsyncGenerator<T> {
	yield* events;
}

let dir: string;
beforeEach(async () => {
	dir = await mkdtemp(join(tmpdir(), "flawlezz-journal-"));
});
afterEach(async () => {
	await rm(dir, { recursive: true, force: true });
});

const at = (iso: string) => Date.parse(iso);
const lines = async (name: string) =>
	(await Bun.file(join(dir, name)).text())
		.trim()
		.split("\n")
		.map((line) => JSON.parse(line) as Record<string, unknown>);
const gunzipped = async (name: string) =>
	new TextDecoder().decode(
		Bun.gunzipSync(await Bun.file(join(dir, name)).bytes()),
	);

describe("folder journal", () => {
	test("keeps one JSON line per entry in the day's file, with the time and an error's message", async () => {
		const journal = await folderJournal(dir, () =>
			at("2026-12-04T07:40:00.000Z"),
		);
		journal.record({ kind: "problem", message: "first" });
		journal.record({
			kind: "decision",
			conversation: mainConversation,
			what: "failed",
			details: { cause: new Error("disk full") },
		});
		await journal.flushed();

		const [first, second] = await lines("2026-12-04.jsonl");
		expect(first).toEqual({
			t: "2026-12-04T07:40:00.000Z",
			kind: "problem",
			message: "first",
		});
		expect(second?.details).toMatchObject({
			cause: { error: "disk full" },
		});
	});

	test("gzips the days before today and deletes the days older than two weeks", async () => {
		await writeFile(join(dir, "2026-12-03.jsonl"), '{"kind":"problem"}\n');
		await writeFile(join(dir, "shell-2026-12-03.jsonl"), "{}\n");
		await writeFile(join(dir, "shell-2026-12-04.jsonl"), "{}\n");
		await writeFile(join(dir, "shell-2026-11-01.jsonl"), "{}\n");
		await writeFile(join(dir, "2026-11-25.jsonl.gz"), Bun.gzipSync("old"));
		await writeFile(join(dir, "2026-11-19.jsonl.gz"), Bun.gzipSync("older"));
		await writeFile(join(dir, "2026-11-01.jsonl"), "oldest\n");
		await writeFile(join(dir, "notes.txt"), "not the journal's");

		const journal = await folderJournal(dir, () =>
			at("2026-12-04T07:40:00.000Z"),
		);
		await journal.flushed();

		expect((await readdir(dir)).sort()).toEqual([
			"2026-11-25.jsonl.gz",
			"2026-12-03.jsonl.gz",
			"notes.txt",
			"shell-2026-12-03.jsonl.gz",
			"shell-2026-12-04.jsonl",
		]);
		expect(await gunzipped("2026-12-03.jsonl.gz")).toBe('{"kind":"problem"}\n');
	});

	test("a late line for a day already gzipped is added to it, never written over it", async () => {
		await writeFile(
			join(dir, "shell-2026-12-03.jsonl.gz"),
			Bun.gzipSync('{"n":1}\n'),
		);
		await writeFile(join(dir, "shell-2026-12-03.jsonl"), '{"n":2}\n');

		const journal = await folderJournal(dir, () =>
			at("2026-12-04T00:00:01.000Z"),
		);
		await journal.flushed();

		expect(await readdir(dir)).toEqual(["shell-2026-12-03.jsonl.gz"]);
		expect(
			gunzipSync(
				await Bun.file(join(dir, "shell-2026-12-03.jsonl.gz")).bytes(),
			).toString(),
		).toBe('{"n":1}\n{"n":2}\n');
	});

	test("a new day starts a new file and gzips the day before", async () => {
		let time = at("2026-12-04T23:59:59.000Z");
		const journal = await folderJournal(dir, () => time);
		journal.record({ kind: "problem", message: "late" });
		time = at("2026-12-05T00:00:01.000Z");
		journal.record({ kind: "problem", message: "early" });
		await journal.flushed();

		expect((await readdir(dir)).sort()).toEqual([
			"2026-12-04.jsonl.gz",
			"2026-12-05.jsonl",
		]);
		expect(await gunzipped("2026-12-04.jsonl.gz")).toContain('"late"');
		expect((await lines("2026-12-05.jsonl"))[0]?.message).toBe("early");
	});
});

describe("journaled model", () => {
	const context = {
		systemPrompt: "Keep sums.",
		messages: [
			{ role: "user" as const, content: "twelve times nine", timestamp: 0 },
		],
		tools: [
			{
				name: "show_sums",
				description: "Shows sums.",
				parameters: {},
			},
		],
	};
	/** A model that streams `events` and ends. */
	const streaming =
		(...events: AssistantMessageEvent[]): TutorModel =>
		() =>
			streamed(...events);
	const replying = (message: AssistantMessage): TutorModel =>
		streaming(
			message.stopReason === "error"
				? { type: "error", reason: "error", error: message }
				: { type: "done", reason: "toolUse", message },
		);

	test("records what it was asked, the reply and how long it took", async () => {
		const journal = memoryJournal();
		const reply = fauxAssistantMessage(
			fauxToolCall("show_sums", { sums: [{ id: "s1", expr: "12 * 9" }] }),
			{ stopReason: "toolUse" },
		);
		const model = journaledModel(replying(reply), "openrouter/haiku", journal);
		for await (const _ of model(context, new AbortController().signal)) {
			// Read to the end, as a caller does.
		}
		expect(journal.entries).toEqual([
			{
				kind: "model-call",
				model: "openrouter/haiku",
				tools: ["show_sums"],
				asked: "twelve times nine",
				ms: expect.any(Number),
				outcome: { ended: "reply", content: reply.content, usage: reply.usage },
			},
		]);
	});

	test("records an error, and a call its caller stopped reading", async () => {
		const journal = memoryJournal();
		const failing = journaledModel(
			replying(
				fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "rate limited",
				}),
			),
			"m",
			journal,
		);
		for await (const _ of failing(context, new AbortController().signal)) {
			// Read to the end.
		}
		const started = fauxAssistantMessage("hi");
		const slow = journaledModel(
			streaming(
				{ type: "start", partial: started },
				{ type: "done", reason: "stop", message: started },
			),
			"m",
			journal,
		);
		for await (const _ of slow(context, new AbortController().signal)) {
			break;
		}
		expect(
			journal.entries.map((entry) => "outcome" in entry && entry.outcome),
		).toEqual([
			{ ended: "error", error: "rate limited" },
			{ ended: "stopped" },
		]);
	});
});
