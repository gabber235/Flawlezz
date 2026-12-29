// The learner stops the tutor's reply: what they could read stays, and the lesson goes on.

import { beforeEach, describe, expect, test } from "bun:test";
import type { LanguageModelV4Content } from "@ai-sdk/provider";
import { api } from "../convex/_generated/api.js";
import {
	scriptedPrompts,
	scriptedReply,
	scriptedSteps,
} from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Learner = Awaited<ReturnType<typeof signIn>>["as"];

const page = { numItems: 20, cursor: null };
const words = Array.from({ length: 100 }, (_, i) => `word${i}`).join(" ");
const said = (text: string): LanguageModelV4Content => ({ type: "text", text });

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	scriptedPrompts.length = 0;
	scriptedSteps.next = undefined;
});

async function lesson() {
	const t = await testBackend();
	const { as } = await signIn(t, "ada@example.test");
	const threadId = await as.mutation(api.lessons.start, {
		provider: "anthropic",
	});
	const settle = async () => {
		await Bun.sleep(10);
		await t.finishInProgressScheduledFunctions();
	};
	return { t, as, threadId, settle };
}

/** What an app shows: it leaves out every row that is not saved in full. */
async function shown(as: Learner, threadId: string) {
	const { page: rows, stopped } = await as.query(api.lessons.messages, {
		threadId,
		paginationOpts: page,
	});
	return {
		stopped,
		rows: rows
			.filter((m) => m.status === "success")
			.map((m) => [m.role, m.text]),
	};
}

/** Waits until the tutor has written some of the long reply, as a learner would. */
async function readSome(as: Learner, threadId: string) {
	for (let i = 0; i < 100; i++) {
		const { streams } = await as.query(api.lessons.messages, {
			threadId,
			paginationOpts: page,
			streamArgs: { kind: "list", startOrder: 0 },
		});
		const live = streams?.kind === "list" ? streams.messages[0] : undefined;
		if (live) {
			const read = await as.query(api.lessons.messages, {
				threadId,
				paginationOpts: page,
				streamArgs: {
					kind: "deltas",
					cursors: [{ streamId: live.streamId, cursor: 0 }],
				},
			});
			if (JSON.stringify(read.streams).includes("word5")) return;
		}
		await Bun.sleep(20);
	}
	throw new Error("The tutor wrote nothing");
}

describe("stopping a reply", () => {
	test("what was written stays, and the tutor remembers it", async () => {
		const { as, threadId, settle } = await lesson();
		scriptedSteps.next = [[said(words)]];
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		await readSome(as, threadId);
		expect(await as.mutation(api.lessons.stop, { threadId })).toBe(true);
		await settle();

		const { rows, stopped } = await shown(as, threadId);
		expect(stopped).toBe(0);
		expect(rows.map(([role]) => role)).toEqual(["user", "assistant"]);
		const kept = rows[1]?.[1] ?? "";
		expect(kept).toStartWith("word0 word1");
		expect(words).toStartWith(kept);
		expect(kept).not.toContain("word99");
		// Nothing is left to stop or to answer.
		expect(await as.mutation(api.lessons.stop, { threadId })).toBe(false);
		expect(await as.mutation(api.lessons.retry, { threadId })).toBe(false);

		await as.mutation(api.lessons.send, { threadId, text: "Go on" });
		await settle();
		expect(JSON.stringify(scriptedPrompts.at(-1))).toContain(kept);
		expect((await shown(as, threadId)).rows).toEqual([
			["user", "Hi"],
			["assistant", kept],
			["user", "Go on"],
			["assistant", scriptedReply],
		]);
	});

	test("words before a tool stay too", async () => {
		const { as, threadId, settle } = await lesson();
		scriptedSteps.next = [
			[
				said("Let me look."),
				{
					type: "tool-call",
					toolCallId: "call",
					toolName: "recall",
					input: JSON.stringify({ query: "routers" }),
				},
			],
			[said(words)],
		];
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		await readSome(as, threadId);
		await as.mutation(api.lessons.stop, { threadId });
		await settle();
		const { rows } = await shown(as, threadId);
		expect(rows).toHaveLength(2);
		expect(rows[1]?.[1]).toStartWith("Let me look.\n\nword0 word1");
	});

	test("stopped before a word, the turn is marked and can still be answered", async () => {
		const { as, threadId, settle } = await lesson();
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		expect(await as.mutation(api.lessons.stop, { threadId })).toBe(true);
		await settle();
		expect(await shown(as, threadId)).toEqual({
			stopped: 0,
			rows: [["user", "Hi"]],
		});
		expect(await as.mutation(api.lessons.retry, { threadId })).toBe(true);
		await settle();
		expect(await shown(as, threadId)).toEqual({
			stopped: null,
			rows: [
				["user", "Hi"],
				["assistant", scriptedReply],
			],
		});
	});

	test("a stop that arrives late leaves the next reply alone", async () => {
		const { as, threadId, settle } = await lesson();
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		await settle();
		await as.mutation(api.lessons.send, { threadId, text: "And then?" });
		const stop = (order: number) =>
			as.mutation(api.lessons.stop, { threadId, order });
		expect(await stop(0)).toBe(false);
		expect(await stop(1)).toBe(true);
	});

	test("a finished reply is left alone", async () => {
		const { as, threadId, settle } = await lesson();
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		await settle();
		expect(await as.mutation(api.lessons.stop, { threadId })).toBe(false);
		expect(await shown(as, threadId)).toEqual({
			stopped: null,
			rows: [
				["user", "Hi"],
				["assistant", scriptedReply],
			],
		});
	});

	test("a home chat can be stopped, by its learner only", async () => {
		const t = await testBackend();
		const { as } = await signIn(t, "ada@example.test");
		await as.action(api.keys.save, { provider: "anthropic", key: "sk-ant-x" });
		const { threadId } = await as.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		const { as: other } = await signIn(t, "bob@example.test");
		await expect(other.mutation(api.home.stop, { threadId })).rejects.toThrow(
			"not yours",
		);
		expect(await as.mutation(api.home.stop, { threadId })).toBe(true);
		await Bun.sleep(10);
		await t.finishInProgressScheduledFunctions();
		const { page: rows, stopped } = await as.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(rows.filter((m) => m.status === "success")).toEqual([]);
		expect(stopped).toBe(0);
	});
});
