// Questions the tutor puts on screen in a lesson, and what the learner sees of its tools.

import { beforeEach, describe, expect, test } from "bun:test";
import process from "node:process";
import type { LanguageModelV4Content } from "@ai-sdk/provider";
import type { StreamArgs } from "@convex-dev/agent";
import { api, internal } from "../convex/_generated/api.js";
import {
	scriptedPrompts,
	scriptedQuestions,
	scriptedReply,
	scriptedSteps,
	scriptedTools,
} from "../convex/scripted.ts";
import { spelledOut } from "../convex/shown.ts";
import { questionIn } from "../convex/tools.ts";
import { replyTo } from "../eval/reply.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = Awaited<ReturnType<typeof signIn>>["as"];

const leadIn = "The entry stays for now.";
const page = { numItems: 20, cursor: null };

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	scriptedPrompts.length = 0;
	scriptedTools.length = 0;
	scriptedSteps.next = undefined;
});

async function settle(t: Backend) {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

const read = (as: Learner, threadId: string) =>
	as.query(api.lessons.messages, { threadId, paginationOpts: page });

/** A lesson in which the learner said `text` and the tutor's turn is over. */
async function lessonAfter(t: Backend, as: Learner, text: string) {
	const threadId = await as.mutation(api.lessons.start, {
		provider: "anthropic",
	});
	await as.mutation(api.lessons.send, { threadId, text });
	await settle(t);
	return threadId;
}

const call = (
	toolName: string,
	input: object,
	toolCallId: string = crypto.randomUUID(),
): LanguageModelV4Content => ({
	type: "tool-call",
	toolCallId,
	toolName,
	input: JSON.stringify(input),
});

test("the lesson writer publishes one bounded drawing with a text fallback and no tool internals", async () => {
	const previous = process.env.FLAWLEZZ_CANVAS_WRITER;
	try {
		delete process.env.FLAWLEZZ_CANVAS_WRITER;
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await lessonAfter(t, ada, "Hello");
		expect(scriptedTools.at(-1)).not.toContain("draw_diagram");
		process.env.FLAWLEZZ_CANVAS_WRITER = "1";
		await ada.mutation(api.home.open, {
			visitKey: "visit-0002",
			provider: "anthropic",
		});
		await settle(t);
		expect(scriptedTools.at(-1)).not.toContain("draw_diagram");
		const drawing = {
			title: "Incline",
			prompt: "Where would you draw the normal?",
			description: "A ramp slopes up to the right.",
			lines: [{ x1: 40, y1: 250, x2: 540, y2: 80 }],
			labels: [{ x: 260, y: 115, text: "ramp" }],
		};
		scriptedSteps.next = [
			[
				call("draw_diagram", {
					...drawing,
					lines: [{ x1: 0, y1: 0, x2: 720, y2: 20 }],
				}),
			],
			[call("draw_diagram", { ...drawing, privateNote: "Hidden" })],
		];
		const threadId = await lessonAfter(t, ada, "Draw an incline");
		expect(scriptedTools.at(-1)).toContain("draw_diagram");
		delete process.env.FLAWLEZZ_CANVAS_WRITER;
		const row = (await read(ada, threadId)).page.at(-1);
		expect(row?.question).toEqual({ kind: "diagram", ...drawing });
		expect(row?.parts).toEqual([
			{ type: "text", text: drawing.description + "\n\n" + drawing.prompt },
		]);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(false);
	} finally {
		if (previous === undefined) delete process.env.FLAWLEZZ_CANVAS_WRITER;
		else process.env.FLAWLEZZ_CANVAS_WRITER = previous;
	}
});

test("the network desk is opt-in and only a validated lesson request ends a turn", async () => {
	const previous = process.env.FLAWLEZZ_NETWORK_DESK;
	try {
		delete process.env.FLAWLEZZ_NETWORK_DESK;
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await lessonAfter(t, ada, "Hello");
		expect(scriptedTools.at(-1)).not.toContain("network_desk");
		process.env.FLAWLEZZ_NETWORK_DESK = "1";
		await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		await settle(t);
		expect(scriptedTools.at(-1)).not.toContain("network_desk");
		const prompt = "What still works when one cable fails?";
		scriptedSteps.next = [
			[call("network_desk", { prompt, setup: "delete" })],
			[
				call("network_desk", {
					prompt,
					setup: "outage",
					privateNote: "Hidden",
				}),
			],
		];
		const threadId = await lessonAfter(t, ada, "Try a failure");
		expect(scriptedTools.at(-1)).toContain("network_desk");
		const rows = (await read(ada, threadId)).page;
		expect(rows.at(-1)?.question).toEqual({
			kind: "network",
			prompt,
			setup: "outage",
		});
		expect(rows.at(-1)?.parts).toEqual([{ type: "text", text: prompt }]);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(false);
	} finally {
		if (previous === undefined) delete process.env.FLAWLEZZ_NETWORK_DESK;
		else process.env.FLAWLEZZ_NETWORK_DESK = previous;
	}
});

describe("a reply that files its notes after its words", () => {
	const note = call("remember", { key: "goal", text: "Pass networking" });

	test("ends the turn, so nobody waits for another call", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[
				{ type: "text", text: leadIn },
				note,
				call("grade", { idea: "timeouts", grade: "good" }),
			],
		];
		const threadId = await lessonAfter(t, ada, "It stays until it times out");
		const { page: rows } = await read(ada, threadId);
		expect(rows.at(-1)).toMatchObject({ status: "success", text: leadIn });
		expect(scriptedPrompts).toHaveLength(1);
		// The notes are kept, and there is nothing left to answer.
		expect(await ada.query(api.notes.list, {})).toHaveLength(1);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(false);
	});

	test("goes on when no words came yet, or a tool found something to use", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		for (const first of [
			[note],
			[
				{ type: "text" as const, text: "One moment." },
				call("recall", { query: "goal" }),
			],
		]) {
			scriptedPrompts.length = 0;
			scriptedSteps.next = [first, [{ type: "text", text: leadIn }]];
			const threadId = await lessonAfter(t, ada, "Where were we?");
			expect(scriptedPrompts).toHaveLength(2);
			const { page: rows } = await read(ada, threadId);
			expect(rows.at(-1)?.text).toContain(leadIn);
		}
	});
});

describe("a question on screen", () => {
	test("ends the turn, is one row with the tutor's words, and is answered in plain words", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[
				{ type: "text", text: leadIn },
				call("ask_question", scriptedQuestions.number),
			],
		];
		const threadId = await lessonAfter(t, ada, "Ask me something");

		const { page: rows } = await read(ada, threadId);
		expect(rows).toHaveLength(2);
		expect(rows.at(-1)).toMatchObject({
			role: "assistant",
			status: "success",
			text: leadIn,
			question: scriptedQuestions.number,
			activity: ["asking"],
		});
		// The tutor waits instead of talking on, and a retry has nothing left to answer.
		expect(scriptedPrompts).toHaveLength(1);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(false);
		await settle(t);
		expect(scriptedPrompts).toHaveLength(1);

		await ada.mutation(api.lessons.send, {
			threadId,
			text: "42 s, I think, but why would it?",
		});
		await settle(t);
		const after = (await read(ada, threadId)).page;
		expect(after.map((m) => m.text)).toEqual([
			"Ask me something",
			leadIn,
			"42 s, I think, but why would it?",
			scriptedReply,
		]);
		// The question stays in the lesson, and the tutor still knows what it asked.
		expect(after[1]?.question).toEqual(rows[1]?.question);
		expect(JSON.stringify(scriptedPrompts.at(-1))).toContain(
			scriptedQuestions.number.prompt,
		);
	});

	test("needs no words around it, and an app without questions can still show it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await lessonAfter(t, ada, "Give me a number question");

		const { page: rows } = await read(ada, threadId);
		expect(rows).toHaveLength(2);
		expect(rows.at(-1)).toMatchObject({
			status: "success",
			text: "",
			question: scriptedQuestions.number,
			parts: [{ type: "text", text: `${scriptedQuestions.number.prompt} (s)` }],
		});
	});

	test("never offers answers to pick from or to put in order", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		for (const kind of ["choice", "order"]) {
			scriptedSteps.next = [
				[
					call("ask_question", {
						kind,
						prompt: "What removes the entry?",
						options: ["A timeout", "The sender"],
					}),
				],
			];
			const threadId = await lessonAfter(t, ada, "Multiple choice, please");
			const shown = JSON.stringify(await read(ada, threadId));
			expect(shown).toContain("What removes the entry?");
			expect(shown).not.toContain("A timeout");
		}
	});

	test("saved with answers before, it comes back as its words only", () => {
		for (const kind of ["choice", "order"]) {
			const old = questionIn({
				toolName: "ask_question",
				output: { kind, prompt: "What removes it?", options: ["Time", "Luck"] },
			});
			expect(old).toEqual({ kind: "open", prompt: "What removes it?" });
			expect(old && spelledOut(old)).toBe("What removes it?");
		}
	});

	test("one that cannot be answered is refused, and the tutor asks again in the same turn", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[call("ask_question", { prompt: "How long?", unit: "x".repeat(21) })],
			[
				call("ask_question", {
					...scriptedQuestions.number,
					answer: "42 is right",
				}),
			],
		];
		const threadId = await lessonAfter(t, ada, "Go on");

		const result = await read(ada, threadId);
		expect(result.page).toHaveLength(2);
		expect(result.page.at(-1)).toMatchObject({
			question: scriptedQuestions.number,
		});
		expect(scriptedPrompts).toHaveLength(2);
		expect(JSON.stringify(result)).not.toContain("is right");
	});

	test("comes once when the turn failed first and the learner asks again", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { code } = await t.action(internal.trials.createInvite, {
			budgetUsd: 5,
			days: 14,
			createdBy: "admin",
		});
		await ada.mutation(api.trials.redeem, { code });
		const endsAt = (at: number) =>
			t.run(async (ctx) => {
				const trial = await ctx.db.query("trials").first();
				if (!trial) throw new Error("No trial");
				await ctx.db.patch(trial._id, { endsAt: at });
			});
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "trial",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "Give me a number question",
		});
		await endsAt(Date.now() - 1);
		await settle(t);
		const failed = (await read(ada, threadId)).page;
		expect(failed.some((m) => m.question)).toBe(false);

		await endsAt(Date.now() + 86_400_000);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(true);
		await settle(t);
		const asked = (await read(ada, threadId)).page.filter((m) => m.question);
		expect(asked.map((m) => m.question?.prompt)).toEqual([
			scriptedQuestions.number.prompt,
		]);
		expect(await ada.mutation(api.lessons.retry, { threadId })).toBe(false);
	});

	test("is for lessons: the home chat has no such tool, and a call there is refused", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[call("ask_question", scriptedQuestions.number)],
			[{ type: "text", text: "Shall we plan?" }],
		];
		const { threadId } = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		await settle(t);
		expect(scriptedTools[0]).not.toContain("ask_question");
		const { page: rows } = await ada.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(rows.at(-1)?.text).toBe("Shall we plan?");

		await lessonAfter(t, ada, "Go on");
		expect(scriptedTools.at(-1)).toContain("ask_question");
	});
});

describe("a question on screen reaches those who read the lesson later", () => {
	const noteOf = () => JSON.stringify(scriptedPrompts.at(-1));

	test("the next home visit knows the question a lesson ended on, as it was shown", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[
				{ type: "text", text: "It stays. ".repeat(60) },
				call("ask_question", { prompt: "How long?", unit: "s" }),
			],
		];
		await lessonAfter(t, ada, "Go on");
		await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		await settle(t);
		expect(noteOf()).toContain("Learner: Go on");
		expect(noteOf()).toContain("You: It stays.");
		expect(noteOf()).toContain("You asked on screen: How long? (s)");
	});

	test("a lesson that ended on a question without words, after many tool steps, is not lost", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			...Array.from({ length: 4 }, () => [call("recall", { query: "timers" })]),
			[call("ask_question", scriptedQuestions.number)],
		];
		await lessonAfter(t, ada, "Go on");
		await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		await settle(t);
		expect(noteOf()).toContain("Learner: Go on");
		expect(noteOf()).toContain(
			`You asked on screen: ${scriptedQuestions.number.prompt} (s)`,
		);
		expect(noteOf()).not.toContain("No notes match");
	});

	test("the evals' learner reads the question, also one without words around it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		const answerTo = async (text: string) => {
			await ada.mutation(api.lessons.send, { threadId, text });
			return await replyTo(t, ada, threadId);
		};
		expect(await answerTo("Give me a number question")).toBe(
			`${scriptedQuestions.number.prompt} (s)`,
		);
		expect(await answerTo("42")).toBe(scriptedReply);
	});
});

describe("what the learner sees of the tutor's tools", () => {
	const secret = "Freezes when timed";
	// Long enough that the reply is still being written when its first words are saved.
	const reply = "Look at the timer again. What starts it? ".repeat(8).trim();
	const id = "call-private-1";
	const steps = (): LanguageModelV4Content[][] => [
		[
			{ type: "reasoning", text: `Thinking: ${secret}` },
			call("grade", { idea: "secret idea", grade: "again" }),
			call("remember", { key: "secret key", text: secret }, id),
		],
		[call("recall", { query: "secret query" })],
		[{ type: "text", text: reply }],
	];
	const hidden = [secret, "secret", id, "Graded", "Noted", 'again"'];

	test("a saved turn names the kinds of tools and nothing that went in or out", async () => {
		const t = await testBackend();
		const { as: ada, userId } = await signIn(t, "ada@example.test");
		scriptedSteps.next = steps();
		const threadId = await lessonAfter(t, ada, "It stays");

		const result = await read(ada, threadId);
		expect(result.page).toHaveLength(2);
		expect(result.page.at(-1)).toMatchObject({
			text: reply,
			activity: ["grading", "noting", "recalling"],
		});
		expect(result.page[0]).not.toHaveProperty("activity");
		const wire = JSON.stringify(result);
		for (const text of [...hidden, userId]) expect(wire).not.toContain(text);
	});

	test("a turn being written shows its tools at work, without what they carry", async () => {
		const t = await testBackend();
		const { as: ada, userId } = await signIn(t, "ada@example.test");
		scriptedSteps.next = steps();
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		await ada.mutation(api.lessons.send, { threadId, text: "It stays" });

		const seen: unknown[] = [];
		const chunks: { type: string; data?: unknown }[] = [];
		const whileWriting = new Set<string>();
		const cursors = new Map<string, number>();
		const ask = async (streamArgs: StreamArgs) => {
			const result = await ada.query(api.lessons.messages, {
				threadId,
				paginationOpts: page,
				streamArgs,
			});
			seen.push(result);
			return result;
		};
		const lookAtList = async () => {
			const { page: rows, streams } = await ask({
				kind: "list",
				startOrder: 0,
			});
			for (const a of rows
				.filter((m) => m.status === "pending")
				.flatMap((m) => m.activity ?? [])) {
				whileWriting.add(a);
			}
			if (streams?.kind !== "list") throw new Error("No stream list");
			for (const { streamId } of streams.messages) {
				cursors.set(streamId, cursors.get(streamId) ?? 0);
			}
		};
		const lookAtDeltas = async () => {
			const { streams } = await ask({
				kind: "deltas",
				cursors: [...cursors].map(([streamId, cursor]) => ({
					streamId,
					cursor,
				})),
			});
			if (streams?.kind !== "deltas") throw new Error("No deltas");
			for (const delta of streams.deltas) {
				// Dropped chunks leave no gap for a reader that follows the cursors.
				expect(delta.start).toBe(cursors.get(delta.streamId) ?? -1);
				cursors.set(delta.streamId, delta.end);
				chunks.push(...delta.parts);
			}
		};
		let writing = true;
		const done = settle(t).then(() => {
			writing = false;
		});
		while (writing) {
			await lookAtList();
			if (cursors.size > 0) await lookAtDeltas();
			await Bun.sleep(5);
		}
		await done;

		expect(whileWriting).toContain("grading");
		expect(
			chunks.filter((c) => c.type === "data-activity").map((c) => c.data),
		).toContain("noting");
		expect(chunks.some((c) => c.type === "text-delta")).toBe(true);
		const allowed = ["text-start", "text-delta", "text-end", "data-activity"];
		expect(chunks.filter((c) => !allowed.includes(c.type))).toEqual([]);
		const wire = JSON.stringify(seen);
		for (const text of [...hidden, userId]) expect(wire).not.toContain(text);
	});

	test("the home chat keeps the same things back, saved and while it is written", async () => {
		const t = await testBackend();
		const { as: ada, userId } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[
				{ type: "reasoning", text: `Thinking: ${secret}` },
				call("remember", { key: "secret key", text: secret }, id),
				call("propose_next", {
					pick: { title: "Timers", why: secret },
					alternatives: [],
				}),
			],
			[{ type: "text", text: reply }],
		];
		const { threadId } = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		const chunks: { type: string; data?: unknown }[] = [];
		const seen: unknown[] = [];
		let writing = true;
		const done = settle(t).then(() => {
			writing = false;
		});
		while (writing) {
			const list = await ada.query(api.home.messages, {
				threadId,
				paginationOpts: page,
				streamArgs: { kind: "list", startOrder: 0 },
			});
			if (list.streams?.kind !== "list") throw new Error("No stream list");
			const deltas = await ada.query(api.home.messages, {
				threadId,
				paginationOpts: page,
				streamArgs: {
					kind: "deltas",
					cursors: list.streams.messages.map(({ streamId }) => ({
						streamId,
						cursor: 0,
					})),
				},
			});
			if (deltas.streams?.kind !== "deltas") throw new Error("No deltas");
			chunks.push(...deltas.streams.deltas.flatMap((d) => d.parts));
			seen.push(list, deltas);
			await Bun.sleep(5);
		}
		await done;
		const saved = await ada.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		seen.push(saved);

		expect(saved.page).toHaveLength(1);
		expect(saved.page[0]).toMatchObject({
			text: reply,
			activity: ["noting", "proposing"],
		});
		expect(chunks.map((c) => c.data)).toContain("proposing");
		expect(chunks.some((c) => c.type === "text-delta")).toBe(true);
		const wire = JSON.stringify(seen);
		for (const text of [...hidden, userId]) expect(wire).not.toContain(text);
		// The proposal itself still reaches the app, through its own query.
		expect((await ada.query(api.home.next, { threadId }))?.pick.title).toBe(
			"Timers",
		);
	});
});
