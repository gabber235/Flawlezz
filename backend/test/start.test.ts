// Start from the home screen: the learner presses Start on the tutor's proposal and lands in a
// new lesson the tutor opens on that step, without saying anything first.

import { beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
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

type Step = { minutes?: number; scope?: string };

/** The tutor's next turn: propose `title` as the pick, then say so. */
function proposes(title: string, step: Step = {}) {
	scriptedSteps.next = [
		[
			{
				type: "tool-call",
				toolCallId: crypto.randomUUID(),
				toolName: "propose_next",
				input: JSON.stringify({
					pick: { title, why: "It builds on routing", ...step },
					alternatives: [{ title: "Review routing tables", why: "Due" }],
				}),
			},
		],
		[{ type: "text", text: `Next: ${title}.` }],
	];
}

/** A home visit where the tutor proposed `title`, and the id of that proposal. */
async function visitProposing(
	t: Backend,
	as: Learner,
	title: string,
	step: Step = {},
	provider: "openrouter" | "trial" = "openrouter",
) {
	proposes(title, step);
	const { threadId } = await as.mutation(api.home.open, {
		visitKey: "visit-0001",
		provider,
	});
	await settle(t);
	const shown = await as.query(api.home.next, { threadId });
	if (!shown) throw new Error("The tutor proposed nothing");
	return { visit: threadId, proposalId: shown.proposalId };
}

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

const lessonsOf = (t: Backend) =>
	t.run((ctx) => ctx.db.query("lessons").collect());

const said = async (as: Learner, threadId: string) =>
	(
		await as.query(api.lessons.messages, { threadId, paginationOpts: page })
	).page.map((m: { role: string; text: string }) => [m.role, m.text]);

describe("starting a lesson from the home screen", () => {
	test("Start opens a new lesson once the one it opened was deleted", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { visit, proposalId } = await visitProposing(t, ada, "Subnet masks");
		const start = () =>
			ada.mutation(api.home.startLesson, { threadId: visit, proposalId });
		const { threadId } = await start();
		await settle(t);
		await ada.mutation(api.lessons.remove, { threadId });
		const again = await start();
		expect(again.threadId).not.toBe(threadId);
		expect(await start()).toEqual(again);
		await settle(t);
		expect(await said(ada, again.threadId)).toEqual([
			["assistant", scriptedReply],
		]);
	});

	test("one Start after agreeing on 5 minutes opens a lesson the tutor starts on that step", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { visit, proposalId: twenty } = await visitProposing(
			t,
			ada,
			"Subnet masks",
			{ minutes: 20 },
		);
		proposes("Subnet masks", {
			minutes: 5,
			scope: "Reading a /24 mask only, no subnetting by hand",
		});
		await ada.mutation(api.home.send, {
			threadId: visit,
			text: "I only have five minutes, just the reading part",
		});
		await settle(t);
		const shown = await ada.query(api.home.next, { threadId: visit });
		expect(shown?.pick.minutes).toBe(5);
		expect(shown?.proposalId).not.toBe(twenty);
		const calls = scriptedPrompts.length;

		const { threadId } = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId: shown?.proposalId ?? "",
		});
		await settle(t);

		// The tutor spoke first, once, and the learner sees only its opening.
		expect(scriptedPrompts).toHaveLength(calls + 1);
		expect(await said(ada, threadId)).toEqual([["assistant", scriptedReply]]);
		// It answered as the lesson tutor, with the lesson's tools.
		expect(scriptedTools.at(-1)).toContain("grade");
		expect(scriptedTools.at(-1)).not.toContain("propose_next");
		const [system, note, ...rest] = lastPrompt();
		expect(system?.text).not.toContain("home screen now");
		// Its prompt is the app's note of the agreed step and nothing of the home chat.
		expect(rest).toEqual([]);
		expect(note?.role).toBe("user");
		expect(note?.text).toStartWith("(Note from the app, not from the learner");
		expect(note?.text).toContain("Step: Subnet masks");
		expect(note?.text).toContain("Why now: It builds on routing");
		expect(note?.text).toContain("Time: about 5 minutes");
		expect(note?.text).toContain(
			"Scope: Reading a /24 mask only, no subnetting by hand",
		);
		expect(note?.text).not.toContain("20 minutes");
		expect(note?.text).not.toContain("five minutes");
		expect(note?.text).not.toContain("Review routing tables");
		expect(note?.text).not.toMatch(/\bI\b/);

		// A lesson like any other: on the visit's key, and the learner carries on with lessons.send.
		const [lesson] = await lessonsOf(t);
		expect(lesson).toMatchObject({ threadId, provider: "openrouter" });
		expect(lesson?.trial).toBeUndefined();
		await ada.mutation(api.lessons.send, { threadId, text: "255 means fixed" });
		await settle(t);
		expect(await said(ada, threadId)).toEqual([
			["assistant", scriptedReply],
			["user", "255 means fixed"],
			["assistant", scriptedReply],
		]);
	});

	test("the scripted tutor proposes, shortens its plan when asked and starts what was agreed", async () => {
		// No steps are set here: this is what a local run with TUTOR_SCRIPT=1 plays.
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { threadId: visit } = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "openrouter",
		});
		await settle(t);
		const shown = () => ada.query(api.home.next, { threadId: visit });
		const say = async (text: string) => {
			await ada.mutation(api.home.send, { threadId: visit, text });
			await settle(t);
		};

		const first = await shown();
		expect(first).toEqual({
			proposalId: expect.any(String),
			pick: {
				title: "Router entries",
				why: "Trace the timeout",
				minutes: 20,
			},
			alternatives: [{ title: "Packets", why: "Follow one packet" }],
		});
		await say("Why this one?");
		expect(await shown()).toEqual(first);
		await say("Make it 5 minutes");
		const revised = await shown();
		expect(revised).toEqual({
			proposalId: expect.any(String),
			pick: {
				title: "Router entries",
				why: "Trace the timeout",
				minutes: 5,
				scope: "One router and one crashed sender",
			},
			alternatives: [],
		});

		await expect(
			ada.mutation(api.home.startLesson, {
				threadId: visit,
				proposalId: first?.proposalId ?? "",
			}),
		).rejects.toThrow("Proposal changed");
		const { threadId } = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId: revised?.proposalId ?? "",
		});
		await settle(t);

		expect(await said(ada, threadId)).toEqual([["assistant", scriptedReply]]);
		expect(lastPrompt()[1]?.text).toContain("Time: about 5 minutes");
		expect(await lessonsOf(t)).toHaveLength(1);
	});

	test("double taps and retries of one Start make one lesson and one reply", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { visit, proposalId } = await visitProposing(t, ada, "Subnet masks");
		const calls = scriptedPrompts.length;

		const taps = await Promise.all([
			ada.mutation(api.home.startLesson, { threadId: visit, proposalId }),
			ada.mutation(api.home.startLesson, { threadId: visit, proposalId }),
		]);
		await settle(t);
		const retry = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId,
		});
		await settle(t);

		expect(taps[1]).toEqual(taps[0]);
		expect(retry).toEqual(taps[0]);
		expect(await lessonsOf(t)).toHaveLength(1);
		expect(scriptedPrompts).toHaveLength(calls + 1);
		expect(await said(ada, retry.threadId)).toEqual([
			["assistant", scriptedReply],
		]);
		const usage = await t.run((ctx) => ctx.db.query("usage").collect());
		expect(usage.filter((u) => u.threadId === retry.threadId)).toHaveLength(1);
	});

	test("a Start that went through stands after the tutor proposes again", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { visit, proposalId } = await visitProposing(t, ada, "Subnet masks");
		const first = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId,
		});
		await settle(t);

		// Back on the home screen, the learner plans the next step.
		proposes("VLANs");
		await ada.mutation(api.home.send, { threadId: visit, text: "What next?" });
		await settle(t);
		const late = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId,
		});
		const next = await ada.query(api.home.next, { threadId: visit });
		const second = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId: next?.proposalId ?? "",
		});
		await settle(t);

		expect(late).toEqual(first);
		expect(second.threadId).not.toBe(first.threadId);
		expect(await lessonsOf(t)).toHaveLength(2);
		expect(lastPrompt()[1]?.text).toContain("Step: VLANs");
	});

	test("a proposal the tutor replaced, or never made, is refused and starts nothing", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { threadId: empty } = await ada.mutation(api.home.open, {
			visitKey: "visit-0000",
			provider: "openrouter",
		});
		await settle(t);
		await expect(
			ada.mutation(api.home.startLesson, { threadId: empty, proposalId: "x" }),
		).rejects.toThrow("Proposal changed");

		const { visit, proposalId: old } = await visitProposing(t, ada, "Subnets");
		proposes("VLANs");
		await ada.mutation(api.home.send, { threadId: visit, text: "Switches?" });
		await settle(t);
		const calls = scriptedPrompts.length;

		await expect(
			ada.mutation(api.home.startLesson, { threadId: visit, proposalId: old }),
		).rejects.toThrow("Proposal changed");
		await expect(
			ada.mutation(api.home.startLesson, {
				threadId: visit,
				proposalId: "made-up",
			}),
		).rejects.toThrow("Proposal changed");
		await settle(t);
		expect(await lessonsOf(t)).toEqual([]);
		expect(scriptedPrompts).toHaveLength(calls);
	});

	test("nobody starts a lesson from someone else's proposal", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		const { visit, proposalId } = await visitProposing(t, ada.as, "Subnets");

		await expect(
			bo.as.mutation(api.home.startLesson, { threadId: visit, proposalId }),
		).rejects.toThrow("not yours");
		await expect(
			t.mutation(api.home.startLesson, { threadId: visit, proposalId }),
		).rejects.toThrow("Sign in first");
		// A lesson's thread is not a home visit.
		const lesson = await bo.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await expect(
			bo.as.mutation(api.home.startLesson, { threadId: lesson, proposalId }),
		).rejects.toThrow("not yours");
		// Ada's own Start still works after the refusals, and is hers.
		const mine = await ada.as.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId,
		});
		await settle(t);
		const rows = await lessonsOf(t);
		expect(rows.find((l) => l.threadId === mine.threadId)?.userId).toBe(
			ada.userId,
		);
		await expect(
			bo.as.query(api.lessons.messages, {
				threadId: mine.threadId,
				paginationOpts: page,
			}),
		).rejects.toThrow("not yours");
	});

	test("a trial visit starts a trial lesson, and a spent trial starts none", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code } = await t.action(internal.trials.createInvite, {
			budgetUsd: 50,
			days: 14,
			createdBy: "admin",
		});
		await ada.as.mutation(api.trials.redeem, { code });
		const { visit, proposalId } = await visitProposing(
			t,
			ada.as,
			"Subnets",
			{},
			"trial",
		);

		const { threadId } = await ada.as.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId,
		});
		await settle(t);
		expect((await lessonsOf(t))[0]).toMatchObject({
			threadId,
			provider: "openrouter",
			trial: true,
		});
		const usage = await t.run((ctx) => ctx.db.query("usage").collect());
		expect(
			usage.filter((u) => u.threadId === threadId).map((u) => u.trial),
		).toEqual([true]);

		// Once the trial is spent, the next proposal starts nothing.
		proposes("VLANs");
		await ada.as.mutation(api.home.send, { threadId: visit, text: "Next?" });
		await settle(t);
		const next = await ada.as.query(api.home.next, { threadId: visit });
		await t.run(async (ctx) => {
			const trial = await ctx.db.query("trials").first();
			if (trial) await ctx.db.patch(trial._id, { spentUsd: 50 });
		});
		await expect(
			ada.as.mutation(api.home.startLesson, {
				threadId: visit,
				proposalId: next?.proposalId ?? "",
			}),
		).rejects.toThrow("budget is used up");
		expect(await lessonsOf(t)).toHaveLength(1);
		// The lesson already started still opens: a retry of its Start costs nothing.
		expect(
			await ada.as.mutation(api.home.startLesson, {
				threadId: visit,
				proposalId,
			}),
		).toEqual({ threadId });
	});

	test("a trial that ran out starts nothing until it is extended, then the same proposal starts", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code } = await t.action(internal.trials.createInvite, {
			budgetUsd: 50,
			days: 14,
			createdBy: "admin",
		});
		await ada.as.mutation(api.trials.redeem, { code });
		const { visit, proposalId } = await visitProposing(
			t,
			ada.as,
			"Subnets",
			{},
			"trial",
		);
		const trialId = await t.run(async (ctx) => {
			const trial = await ctx.db.query("trials").first();
			if (!trial) throw new Error("No trial");
			await ctx.db.patch(trial._id, { endsAt: Date.now() - 1 });
			return trial._id;
		});
		const start = () =>
			ada.as.mutation(api.home.startLesson, { threadId: visit, proposalId });

		await expect(start()).rejects.toThrow("Your trial has ended");
		await expect(
			ada.as.mutation(api.home.send, { threadId: visit, text: "Shorter?" }),
		).rejects.toThrow("Your trial has ended");
		expect(await lessonsOf(t)).toEqual([]);

		await t.mutation(internal.trials.changeTrial, { trialId, extendDays: 7 });
		const { threadId } = await start();
		await settle(t);
		expect(await said(ada.as, threadId)).toEqual([
			["assistant", scriptedReply],
		]);
	});

	test("a visit whose key is gone starts no lesson", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { visit, proposalId } = await visitProposing(t, ada, "Subnets");
		// Without the scripted tutor, starting needs the learner's own key for the provider.
		delete process.env.TUTOR_SCRIPT;

		await expect(
			ada.mutation(api.home.startLesson, { threadId: visit, proposalId }),
		).rejects.toThrow("Connect a model first");
		expect(await lessonsOf(t)).toEqual([]);
	});
});
