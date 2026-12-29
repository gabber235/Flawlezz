import { beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
import { trialBlock, trialPeriod } from "../convex/trials.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
});

const invite = (t: Backend, budgetUsd = 5, days = 14) =>
	t.action(internal.trials.createInvite, {
		budgetUsd,
		days,
		createdBy: "admin",
	});

async function say(t: Backend, as: Learner, threadId: string, text: string) {
	await as.mutation(api.lessons.send, { threadId, text });
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

const usageOf = (t: Backend, userId: string) =>
	t.run((ctx) =>
		ctx.db
			.query("usage")
			.withIndex("by_user", (q) => q.eq("userId", userId))
			.collect(),
	);

describe("trials", () => {
	test("an invite code starts a trial once, typed any way", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		const { code } = await invite(t);
		expect(code).toMatch(/^FLZ-[2-9A-Z]{4}-[2-9A-Z]{4}-[2-9A-Z]{4}$/);

		await expect(
			ada.as.mutation(api.trials.redeem, { code: "FLZ-AAAA-BBBB-CCCC" }),
		).rejects.toThrow("does not work");
		await ada.as.mutation(api.trials.redeem, {
			code: ` ${code.toLowerCase().replaceAll("-", " ")} `,
		});
		expect(await ada.as.query(api.trials.mine, {})).toMatchObject({
			budgetUsd: 5,
			spentUsd: 0,
			active: true,
		});
		await expect(bo.as.mutation(api.trials.redeem, { code })).rejects.toThrow(
			"does not work",
		);
		const second = await invite(t);
		await expect(
			ada.as.mutation(api.trials.redeem, { code: second.code }),
		).rejects.toThrow("already have a trial");
		await expect(
			t.mutation(api.trials.redeem, { code: second.code }),
		).rejects.toThrow("Sign in first");
	});

	test("a revoked invite does not work", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code, inviteId } = await invite(t);
		await t.mutation(internal.trials.revokeInvite, { inviteId });
		await expect(ada.as.mutation(api.trials.redeem, { code })).rejects.toThrow(
			"does not work",
		);
		const [listed] = await t.query(internal.trials.listInvites, {});
		expect(listed?.state).toBe("revoked");
	});

	test("trial lessons are charged until the budget is spent", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await expect(
			ada.as.mutation(api.lessons.start, { provider: "trial" }),
		).rejects.toThrow("no trial");
		const { code } = await invite(t, 0.0001);
		await ada.as.mutation(api.trials.redeem, { code });

		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "trial",
		});
		await say(t, ada.as, threadId, "Teach me subnetting");
		const usage = await usageOf(t, ada.userId);
		expect(usage.map((u) => [u.kind, u.trial])).toContainEqual(["tutor", true]);
		// The scripted model reports no cost, so the trial is charged at the fallback price.
		const trial = await ada.as.query(api.trials.mine, {});
		expect(trial?.spentUsd).toBeGreaterThan(0.0001);
		expect(trial?.active).toBe(false);

		await expect(
			ada.as.mutation(api.lessons.start, { provider: "trial" }),
		).rejects.toThrow("budget is used up");
		await expect(
			ada.as.mutation(api.lessons.send, { threadId, text: "One more" }),
		).rejects.toThrow("budget is used up");
	});

	test("an admin can raise the budget, extend or end a trial", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code } = await invite(t, 1, 7);
		await ada.as.mutation(api.trials.redeem, { code });
		const [listed] = await t.query(internal.trials.listTrials, {});
		const trialId = listed!.trialId;

		await t.mutation(internal.trials.changeTrial, {
			trialId,
			budgetUsd: 20,
			extendDays: 7,
		});
		const raised = await ada.as.query(api.trials.mine, {});
		expect(raised?.budgetUsd).toBe(20);
		expect(raised!.endsAt - listed!.endsAt).toBeGreaterThan(6.9 * 86_400_000);

		await t.mutation(internal.trials.changeTrial, { trialId, end: true });
		expect((await ada.as.query(api.trials.mine, {}))?.active).toBe(false);
		const [ended] = await t.query(internal.trials.listTrials, {});
		expect(ended?.state).toBe("Your trial has ended");
	});

	test("memory helpers stay on in a trial and are charged to it", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.profile.setHelpers, { on: false });
		// Enough notes that they have to be searched and chosen from.
		for (let size = 20; size < 30; size++) {
			await ada.as.mutation(api.notes.save, {
				key: `subnetting ${size}`,
				text: `Confuses /${size} and /${size + 1}`,
			});
		}
		const { code } = await invite(t);
		await ada.as.mutation(api.trials.redeem, { code });
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "trial",
		});
		await say(t, ada.as, threadId, "Subnetting confuses me");

		const kinds = (await usageOf(t, ada.userId)).map((u) => [u.kind, u.trial]);
		expect(kinds).toContainEqual(["embed", true]);
		expect(kinds).toContainEqual(["judge", true]);
	});

	test("usage is summed per learner and model", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.action(api.keys.save, {
			provider: "openrouter",
			key: "sk-or-v1-ada-own-key",
		});
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await say(t, ada.as, threadId, "Hello");
		await say(t, ada.as, threadId, "Again");

		const rows = await t.query(internal.usage.summary, { since: 0 });
		const tutor = rows.find((r) => r.model === "mock-model-id");
		expect(tutor).toMatchObject({ userId: ada.userId, trial: false, calls: 2 });
		// Own key calls report tokens; only OpenRouter reports cost.
		expect(tutor?.costUsd).toBe(0);
	});
});

describe("weekly allowances", () => {
	const week = 7 * 86_400_000;

	test("converting a one-time trial keeps spend and the original redemption schedule", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { code, inviteId } = await invite(t, 1, 14);
		await ada.as.mutation(api.trials.redeem, { code });
		const [trial] = await t.query(internal.trials.listTrials, {});
		const trialId = trial!.trialId;
		await t.run((ctx) => ctx.db.patch(trialId, { spentUsd: 0.0055 }));
		const convert = { trialId, renewal: "weekly", budgetUsd: 5 } as const;
		for (const bad of [
			{ budgetUsd: undefined },
			{ budgetUsd: 0 },
			{ end: true },
			{ extendDays: 1 },
		]) {
			await expect(
				t.mutation(internal.trials.changeTrial, { ...convert, ...bad }),
			).rejects.toThrow();
		}
		expect(await ada.as.query(api.trials.mine, {})).toMatchObject({
			budgetUsd: 1,
			spentUsd: 0.0055,
			endsAt: trial!.endsAt,
		});
		for (let attempt = 0; attempt < 2; attempt++) {
			await t.mutation(internal.trials.changeTrial, convert);
			expect(await ada.as.query(api.trials.mine, {})).toMatchObject({
				renewal: "weekly",
				budgetUsd: 5,
				spentUsd: 0.0055,
				active: true,
				endsAt: trial!.endsAt - week,
			});
		}
		expect(
			(await t.run((ctx) => ctx.db.get(inviteId)))?.renewal,
		).toBeUndefined();
		await t.mutation(internal.trials.changeTrial, { trialId, end: true });
		await expect(
			t.mutation(internal.trials.changeTrial, convert),
		).rejects.toThrow("unexpired");
	});

	async function allowance() {
		const t = await testBackend();
		const email = "ada@example.test";
		const ada = await signIn(t, email);
		const { code } = await t.action(internal.trials.createInvite, {
			renewal: "weekly",
			budgetUsd: 5,
			createdBy: "admin",
		});
		await ada.as.mutation(api.trials.redeem, { code });
		const trial = await t.run((ctx) => ctx.db.query("trials").unique());
		if (!trial) throw new Error("Missing trial");
		const charge = (
			costUsd: number,
			kind: "tutor" | "judge" | "embed" = "tutor",
		) =>
			t.mutation(internal.usage.record, {
				userId: ada.userId,
				trial: true,
				kind,
				model: "test",
				provider: "openrouter",
				inputTokens: 1,
				outputTokens: 1,
				costUsd,
			});
		return {
			t,
			ada,
			trial,
			email,
			charge,
			mine: () => ada.as.query(api.trials.mine, {}),
		};
	}

	test("requires an explicit plan and a valid budget", async () => {
		const t = await testBackend();
		for (const terms of [
			{},
			{ days: 0 },
			{ days: 1.5 },
			{ renewal: "weekly", days: 7 },
			{ renewal: "weekly", budgetUsd: 501 },
			{ renewal: "weekly", budgetUsd: 0 },
		] as const) {
			await expect(
				t.action(internal.trials.createInvite, {
					createdBy: "admin",
					budgetUsd: 2,
					...terms,
				}),
			).rejects.toThrow();
		}
		expect(await t.query(internal.trials.listInvites, {})).toHaveLength(0);
	});

	test("single-use code, exact seven-day boundaries and no carryover", async () => {
		const { t, trial } = await allowance();
		const [invite] = await t.query(internal.trials.listInvites, {});
		const redeemed = await t.run((ctx) => ctx.db.get(trial.inviteId));
		expect(invite).toMatchObject({
			state: "redeemed",
			renewal: "weekly",
			days: 7,
		});
		expect(trial.endsAt).toBe(redeemed!.redeemedAt! + week);
		const partial = { ...trial, spentUsd: 2 };
		expect(trialPeriod(partial, trial.endsAt - 1).spentUsd).toBe(2);
		expect(trialPeriod(partial, trial.endsAt)).toEqual({
			spentUsd: 0,
			endsAt: trial.endsAt + week,
		});
		expect(trialPeriod(partial, trial.endsAt + 8.5 * week)).toEqual({
			spentUsd: 0,
			endsAt: trial.endsAt + 9 * week,
		});
		expect(trialBlock({ ...partial, renewal: undefined }, trial.endsAt)).toBe(
			"Your trial has ended",
		);
	});

	test("spent credit pauses access, then refills for learners, admins and metering after missed weeks", async () => {
		const { t, ada, trial, email, charge, mine } = await allowance();
		await charge(5);
		const another = await invite(t);
		await expect(
			ada.as.mutation(api.trials.redeem, { code: another.code }),
		).rejects.toThrow("already have a trial");
		await expect(
			ada.as.mutation(api.lessons.start, { provider: "trial" }),
		).rejects.toThrow("weekly allowance is used up");
		await expect(
			ada.as.mutation(api.home.open, {
				provider: "trial",
				visitKey: "weekly-visit",
			}),
		).rejects.toThrow("weekly allowance is used up");
		expect(await mine()).toMatchObject({
			active: false,
			renewal: "weekly",
			spentUsd: 5,
		});
		const boundary = Date.now() - 3 * week - 1000;
		await t.run((ctx) => ctx.db.patch(trial._id, { endsAt: boundary }));
		const balance = {
			budgetUsd: 5,
			spentUsd: 0,
			renewal: "weekly",
			endsAt: boundary + 4 * week,
		};
		expect(await mine()).toMatchObject({ ...balance, active: true });
		expect(
			(await t.query(internal.admin.learner, { email }))?.trial,
		).toMatchObject({ ...balance, state: "active" });
		expect((await t.query(internal.trials.listTrials, {}))[0]).toMatchObject(
			balance,
		);
		expect(
			await t.query(internal.trials.activeTrial, { userId: ada.userId }),
		).toBeNull();
		await ada.as.mutation(api.lessons.start, { provider: "trial" });
		await Promise.all([charge(0.25, "embed"), charge(1, "judge"), charge(2)]);
		expect(await mine()).toMatchObject({
			...balance,
			spentUsd: 3.25,
			active: true,
		});
		expect(
			(await t.query(internal.usage.summary, { since: 0 }))[0],
		).toMatchObject({ calls: 4, costUsd: 8.25 });
	});

	test("budget changes preserve spend and cadence, cancellation stops refills and frees the learner for another invite", async () => {
		const { t, ada, trial, charge, mine } = await allowance();
		const trialId = trial._id;
		await charge(2);
		await expect(
			t.mutation(internal.trials.changeTrial, { trialId, budgetUsd: 0 }),
		).rejects.toThrow("positive weekly budget");
		await t.mutation(internal.trials.changeTrial, { trialId, budgetUsd: 1 });
		expect(await mine()).toMatchObject({ active: false, spentUsd: 2 });
		await t.mutation(internal.trials.changeTrial, { trialId, budgetUsd: 8 });
		expect(await mine()).toMatchObject({
			active: true,
			spentUsd: 2,
			endsAt: trial.endsAt,
		});
		await expect(
			t.mutation(internal.trials.changeTrial, { trialId, extendDays: 2 }),
		).rejects.toThrow("renew automatically");
		await t.mutation(internal.trials.changeTrial, { trialId, end: true });
		expect(await mine()).toMatchObject({
			active: false,
			ended: true,
			spentUsd: 2,
		});
		const ended = await t.run((ctx) => ctx.db.get(trialId));
		expect(trialBlock(ended, trial.endsAt + 4 * week)).toBe(
			"Your trial has ended",
		);
		expect(trialPeriod(ended!, trial.endsAt + 4 * week).spentUsd).toBe(2);
		const next = await invite(t, 3, 10);
		await ada.as.mutation(api.trials.redeem, { code: next.code });
		expect(await mine()).toMatchObject({
			active: true,
			budgetUsd: 3,
			spentUsd: 0,
		});
	});
});

describe("reported cost", () => {
	test("adds what the provider charged a key we bring to OpenRouter", async () => {
		const { reportedCost } = await import("../convex/usage.ts");
		const report = (usage: object) => reportedCost({ openrouter: { usage } });
		expect(report({ cost: 0.002 })).toBe(0.002);
		expect(
			report({ cost: 0, costDetails: { upstreamInferenceCost: 0.0001 } }),
		).toBe(0.0001);
		expect(report({})).toBeUndefined();
		expect(reportedCost(undefined)).toBeUndefined();
	});
});
