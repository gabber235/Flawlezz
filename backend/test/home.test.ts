import { beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
import { cut } from "../convex/home.ts";
import {
	scriptedPrompts,
	scriptedReply,
	scriptedSteps,
	scriptedTools,
} from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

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

/** Lets the scheduled reply run; the scripted model streams on real timers. */
async function settle(t: Backend) {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

async function open(t: Backend, as: Learner, visitKey: string) {
	const visit = await as.mutation(api.home.open, {
		visitKey,
		provider: "openrouter",
	});
	await settle(t);
	return visit;
}

const said = async (as: Learner, threadId: string) =>
	(
		await as.query(api.home.messages, { threadId, paginationOpts: page })
	).page.map((m: { role: string; text: string }) => [m.role, m.text]);

/** The text of each message the tutor was last sent, system first. */
function lastPrompt(): { role: string; text: string }[] {
	const prompt = scriptedPrompts.at(-1) as {
		role: string;
		content: string | { type: string; text?: string }[];
	}[];
	return prompt.map((m) => ({
		role: m.role,
		text:
			typeof m.content === "string"
				? m.content
				: m.content.map((p) => p.text ?? "").join("\n"),
	}));
}

const visitsOf = (t: Backend) =>
	t.run((ctx) => ctx.db.query("homeVisits").collect());

describe("home chat", () => {
	test("a visit opens with the tutor's greeting and the app's note stays hidden", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");

		const { threadId, fresh } = await open(t, ada, "visit-0001");

		expect(fresh).toBe(true);
		expect(await said(ada, threadId)).toEqual([["assistant", scriptedReply]]);
		const [system, note] = lastPrompt();
		expect(system?.text).toContain("home screen");
		expect(system?.text).toContain("one open invitation");
		expect(system?.text).toContain("Reserve buttons for logistics");
		expect(system?.text).toContain(":::card[");
		expect(system?.text).not.toContain("Include an unsure option");
		expect(note?.role).toBe("user");
		expect(note?.text).toContain("Note from the app");
		expect(note?.text).toContain("first visit");
	});

	test("the opening proposes from what the tutor knows about the learner", async () => {
		const t = await testBackend();
		const { as: ada, userId } = await signIn(t, "ada@example.test");
		await ada.mutation(api.profile.set, {
			goal: "Pass the CCNA",
			examDate: "2027-02-01",
		});
		await ada.mutation(api.notes.save, {
			key: "teaching: pace",
			text: "Wants short steps with one example each",
		});
		await t.run((ctx) =>
			ctx.db.insert("ideas", {
				userId,
				name: "subnet masks",
				card: {},
				due: Date.now() - 2 * 24 * 60 * 60 * 1000,
			}),
		);
		const lesson = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, {
			threadId: lesson,
			text: "Why do routers drop old entries?",
		});
		await settle(t);

		await open(t, ada, "visit-0001");

		const note = lastPrompt()[1]?.text ?? "";
		expect(note).toContain("Goal: Pass the CCNA");
		expect(note).toContain("Exam date: 2027-02-01");
		expect(note).toContain("teaching: pace: Wants short steps");
		expect(note).toContain("subnet masks (due 2 days ago)");
		expect(note).toContain("Learner: Why do routers drop old entries?");
		expect(note).toContain(`You: ${scriptedReply}`);
		expect(note).not.toContain("first visit");
		expect(note).not.toContain("finished it");

		await ada.mutation(api.lessons.finish, { threadId: lesson });
		await open(t, ada, "visit-0002");
		expect(lastPrompt()[1]?.text).toContain("ago, and they finished it:");
	});

	test("opening the same visit again, as on a reconnect, greets once", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");

		const first = await open(t, ada, "visit-0001");
		const calls = scriptedPrompts.length;
		const again = await open(t, ada, "visit-0001");
		const [x, y] = await Promise.all([
			ada.mutation(api.home.open, {
				visitKey: "visit-0001",
				provider: "anthropic",
			}),
			ada.mutation(api.home.open, {
				visitKey: "visit-0001",
				provider: "trial",
			}),
		]);
		await settle(t);

		expect(again).toEqual({ threadId: first.threadId, fresh: false });
		expect(x.threadId).toBe(first.threadId);
		expect(y.threadId).toBe(first.threadId);
		expect(await visitsOf(t)).toHaveLength(1);
		// The first choice of key stays.
		expect((await visitsOf(t))[0]?.provider).toBe("openrouter");
		expect(scriptedPrompts).toHaveLength(calls);
		expect(await said(ada, first.threadId)).toEqual([
			["assistant", scriptedReply],
		]);
	});

	test("a new visit is a fresh chat that knows how the last one ended", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const first = await open(t, ada, "visit-0001");
		await ada.mutation(api.home.send, {
			threadId: first.threadId,
			text: "Let's plan for next week",
		});
		await settle(t);

		const second = await open(t, ada, "visit-0002");

		expect(second.fresh).toBe(true);
		expect(second.threadId).not.toBe(first.threadId);
		expect(await said(ada, second.threadId)).toEqual([
			["assistant", scriptedReply],
		]);
		const note = lastPrompt()[1]?.text ?? "";
		expect(note).toContain("The last home visit");
		expect(note).toContain("Learner: Let's plan for next week");
		// The last visit's own opening note is not part of how it ended.
		expect(note.split("Note from the app")).toHaveLength(2);
		// Home visits are not lessons.
		expect(await t.run((ctx) => ctx.db.query("lessons").collect())).toEqual([]);
	});

	test("the tutor's proposal is shown with up to two alternatives, and replaced when it proposes again", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const propose = (title: string, alternatives: string[]) => [
			[
				{
					type: "tool-call" as const,
					toolCallId: crypto.randomUUID(),
					toolName: "propose_next",
					input: JSON.stringify({
						pick: { title, why: "It builds on routing", minutes: 15 },
						alternatives: alternatives.map((a) => ({
							title: a,
							why: "Due",
						})),
					}),
				},
			],
			[{ type: "text" as const, text: `Next: ${title}.` }],
		];

		scriptedSteps.next = propose("Subnet masks", ["Review routing tables"]);
		const { threadId } = await open(t, ada, "visit-0001");

		expect(scriptedTools[0]).toContain("propose_next");
		expect(await ada.query(api.home.next, { threadId })).toEqual({
			proposalId: expect.any(String),
			pick: { title: "Subnet masks", why: "It builds on routing", minutes: 15 },
			alternatives: [{ title: "Review routing tables", why: "Due" }],
		});

		scriptedSteps.next = propose("VLANs", ["A", "B"]);
		await ada.mutation(api.home.send, {
			threadId,
			text: "Something on switches instead",
		});
		await settle(t);
		expect((await ada.query(api.home.next, { threadId }))?.pick.title).toBe(
			"VLANs",
		);
		// Nothing was started for the learner.
		expect(await t.run((ctx) => ctx.db.query("lessons").collect())).toEqual([]);
	});

	test("the home chat never grades, even when the model tries", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		scriptedSteps.next = [
			[
				{
					type: "tool-call",
					toolCallId: "grade-1",
					toolName: "grade",
					input: JSON.stringify({ idea: "subnet masks", grade: "good" }),
				},
			],
			[{ type: "text", text: "Hello." }],
		];

		await open(t, ada, "visit-0001");

		expect(scriptedTools[0]).not.toContain("grade");
		expect(scriptedTools[0]).toEqual(
			expect.arrayContaining([
				"remember",
				"forget",
				"recall",
				"update_profile",
			]),
		);
		expect(await t.run((ctx) => ctx.db.query("ideas").collect())).toEqual([]);
		expect(await t.run((ctx) => ctx.db.query("reviews").collect())).toEqual([]);
	});

	test("lessons keep their own tools and prompt", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, { threadId, text: "hi" });
		await settle(t);

		expect(scriptedTools[0]).toContain("grade");
		expect(scriptedTools[0]).not.toContain("propose_next");
		expect(lastPrompt()[0]?.text).not.toContain("home screen");
	});

	test("nobody reads, writes or reuses someone else's home chat", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		await ada.as.mutation(api.notes.save, {
			key: "secret",
			text: "Ada's own note",
		});
		const { threadId } = await open(t, ada.as, "visit-0001");

		await expect(
			bo.as.query(api.home.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("not yours");
		await expect(
			bo.as.mutation(api.home.send, { threadId, text: "hello" }),
		).rejects.toThrow("not yours");
		await expect(bo.as.query(api.home.next, { threadId })).rejects.toThrow(
			"not yours",
		);

		// The same visit key is a different visit for someone else, built from their own context.
		const theirs = await open(t, bo.as, "visit-0001");
		expect(theirs.fresh).toBe(true);
		expect(theirs.threadId).not.toBe(threadId);
		expect(lastPrompt()[1]?.text).not.toContain("Ada's own note");

		await expect(
			t.mutation(api.home.open, {
				visitKey: "visit-0003",
				provider: "openrouter",
			}),
		).rejects.toThrow("Sign in first");
		await ada.signOut();
		await expect(
			ada.as.query(api.home.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("Sign in first");
	});

	test("a visit needs a connected model and a well formed key", async () => {
		delete process.env.TUTOR_SCRIPT;
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await expect(
			ada.mutation(api.home.open, {
				visitKey: "visit-0001",
				provider: "anthropic",
			}),
		).rejects.toThrow("Connect a model first");
		await expect(
			ada.mutation(api.home.open, { visitKey: "x", provider: "trial" }),
		).rejects.toThrow("visit key");
		await expect(
			ada.mutation(api.home.open, {
				visitKey: "visit-0001",
				provider: "trial",
			}),
		).rejects.toThrow();
		expect(await visitsOf(t)).toEqual([]);
	});
	test("home turns are metered and charged to a trial like lessons, and stop when it is spent", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code } = await t.action(internal.trials.createInvite, {
			budgetUsd: 0.0001,
			days: 14,
			createdBy: "admin",
		});
		await ada.as.mutation(api.trials.redeem, { code });

		const { threadId } = await ada.as.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "trial",
		});
		await settle(t);
		// A reconnect to the same visit costs nothing more.
		const before = (await ada.as.query(api.trials.mine, {}))?.spentUsd;
		await open(t, ada.as, "visit-0001");

		// The greeting is two model calls, the proposal and then the words, and both are charged.
		const usage = await t.run((ctx) => ctx.db.query("usage").collect());
		expect(usage.map((u) => [u.kind, u.trial, u.threadId])).toEqual([
			["tutor", true, threadId],
			["tutor", true, threadId],
		]);
		const trial = await ada.as.query(api.trials.mine, {});
		expect(trial?.spentUsd).toBe(before as number);
		expect(trial?.active).toBe(false);
		await expect(
			ada.as.mutation(api.home.send, { threadId, text: "One more" }),
		).rejects.toThrow("budget is used up");
		await expect(
			ada.as.mutation(api.home.open, {
				visitKey: "visit-0002",
				provider: "trial",
			}),
		).rejects.toThrow("budget is used up");
	});

	test("home turns are logged unless the learner opted out", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		await bo.as.mutation(api.logs.keep, { on: false });

		const kept = await open(t, ada.as, "visit-0001");
		await open(t, bo.as, "visit-0001");

		const logs = await t.run((ctx) => ctx.db.query("logs").collect());
		// One log per model call of her greeting, and none of the learner who opted out.
		expect(logs.map((l) => [l.userId, l.threadId])).toEqual([
			[ada.userId, kept.threadId],
			[ada.userId, kept.threadId],
		]);
		const usage = await t.run((ctx) => ctx.db.query("usage").collect());
		expect(new Set(usage.map((u) => u.userId))).toEqual(
			new Set([ada.userId, bo.userId]),
		);
	});
	test("a long message in the note is cut whole, never inside an emoji", async () => {
		// The emoji's two UTF-16 units sit at 298 and 299, where a cut by units would split it.
		const long = `${"a".repeat(298)}😀${"b".repeat(10)}`;
		const short = cut(long);
		expect(short).toBe(`${"a".repeat(298)}😀…`);
		expect(Array.from(short)).toHaveLength(300);
		expect(short.isWellFormed()).toBe(true);
		expect(cut("  one\n two  ")).toBe("one two");

		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const lesson = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, { threadId: lesson, text: long });
		await settle(t);
		await open(t, ada, "visit-0001");
		const note = lastPrompt()[1]?.text ?? "";
		expect(note).toContain(`Learner: ${short}`);
		expect(note.isWellFormed()).toBe(true);
	});
});
