import { beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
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
		await ada.as.mutation(api.notes.save, {
			key: "subnetting",
			text: "Confuses /26 and /27",
		});
		const { code } = await invite(t);
		await ada.as.mutation(api.trials.redeem, { code });
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "trial",
		});
		await say(t, ada.as, threadId, "Subnetting with /26 please");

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
