// A reply that failed: the learner fixes the cause and asks again, and the tutor answers what
// was already said, once.

import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
import { scriptedPrompts, scriptedReply } from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

const page = { numItems: 20, cursor: null };
const realFetch = globalThis.fetch;

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	scriptedPrompts.length = 0;
});
afterEach(() => {
	globalThis.fetch = realFetch;
});

async function settle(t: Backend) {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

const said = async (
	as: Learner,
	query: typeof api.home.messages | typeof api.lessons.messages,
	threadId: string,
) =>
	(await as.query(query, { threadId, paginationOpts: page })).page
		.filter((m: { status: string }) => m.status === "success")
		.map((m: { role: string; text: string }) => [m.role, m.text]);

/** A learner on a trial, and ways to end it early and to give it more days. */
async function onTrial(t: Backend) {
	const ada = await signIn(t, "ada@example.test");
	const { code } = await t.action(internal.trials.createInvite, {
		budgetUsd: 5,
		days: 14,
		createdBy: "admin",
	});
	await ada.as.mutation(api.trials.redeem, { code });
	const trialId = await t.run(async (ctx) => {
		const trial = await ctx.db.query("trials").first();
		if (!trial) throw new Error("No trial");
		return trial._id;
	});
	return {
		...ada,
		expire: () =>
			t.run((ctx) => ctx.db.patch(trialId, { endsAt: Date.now() - 1 })),
		extend: () =>
			t.mutation(internal.trials.changeTrial, { trialId, extendDays: 7 }),
	};
}

describe("asking again after a failed reply", () => {
	test("a greeting refused because the trial ran out comes once the trial is extended", async () => {
		const t = await testBackend();
		const ada = await onTrial(t);
		const { threadId } = await ada.as.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "trial",
		});
		// The trial runs out after the visit opened and before the tutor speaks.
		await ada.expire();
		await settle(t);
		expect(await said(ada.as, api.home.messages, threadId)).toEqual([]);

		const retry = () => ada.as.mutation(api.home.retry, { threadId });
		await expect(retry()).rejects.toThrow("Your trial has ended");
		await ada.extend();
		// Pressed twice, it still greets once.
		expect(await Promise.all([retry(), retry()])).toEqual([true, true]);
		await settle(t);

		expect(await said(ada.as, api.home.messages, threadId)).toEqual([
			["assistant", scriptedReply],
		]);
		const next = await ada.as.query(api.home.next, { threadId });
		expect(next?.pick.title).toBe("Router entries");
		const calls = scriptedPrompts.length;
		expect(await retry()).toBe(false);
		await settle(t);
		expect(scriptedPrompts).toHaveLength(calls);
	});

	test("a lesson's opening and a later answer are both answered on retry", async () => {
		const t = await testBackend();
		const ada = await onTrial(t);
		const visit = await ada.as.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "trial",
		});
		await settle(t);
		const next = await ada.as.query(api.home.next, {
			threadId: visit.threadId,
		});
		const { threadId } = await ada.as.mutation(api.home.startLesson, {
			threadId: visit.threadId,
			proposalId: next?.proposalId ?? "",
		});
		const failThenRetry = async () => {
			await ada.expire();
			await settle(t);
			await ada.extend();
			expect(await ada.as.mutation(api.lessons.retry, { threadId })).toBe(true);
			await settle(t);
		};
		await failThenRetry();
		expect(await said(ada.as, api.lessons.messages, threadId)).toEqual([
			["assistant", scriptedReply],
		]);

		await ada.as.mutation(api.lessons.send, { threadId, text: "It stays" });
		await failThenRetry();
		expect(await said(ada.as, api.lessons.messages, threadId)).toEqual([
			["assistant", scriptedReply],
			["user", "It stays"],
			["assistant", scriptedReply],
		]);
	});

	test("a key the provider refused is answered after the learner saves a good one", async () => {
		// The real model path: the provider answers 401, which the Agent never repeats itself.
		delete process.env.TUTOR_SCRIPT;
		let calls = 0;
		globalThis.fetch = (async () => {
			calls++;
			return Response.json(
				{
					type: "error",
					error: { type: "authentication_error", message: "invalid x-api-key" },
				},
				{ status: 401 },
			);
		}) as unknown as typeof fetch;
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const save = (key: string) =>
			ada.action(api.keys.save, { provider: "anthropic", key });
		await save("sk-ant-mistyped");
		const { threadId } = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "anthropic",
		});
		await settle(t);
		expect(calls).toBe(1);
		const shown = await ada.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		// The app can tell a failed reply from one still being written.
		expect(shown.page.map((m: { status: string }) => m.status)).toEqual([
			"failed",
		]);

		await save("sk-ant-corrected");
		process.env.TUTOR_SCRIPT = "1";
		expect(await ada.mutation(api.home.retry, { threadId })).toBe(true);
		await settle(t);

		const after = await ada.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(
			after.page.map((m: { status: string; text: string }) => [
				m.status,
				m.text,
			]),
		).toEqual([["success", scriptedReply]]);
	});

	test("a message sent after the key was removed is refused, not left unanswered", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await ada.action(api.keys.save, {
			provider: "openrouter",
			key: "sk-or-v1-ada",
		});
		const visit = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "openrouter",
		});
		const lesson = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await settle(t);
		await ada.mutation(api.keys.remove, { provider: "openrouter" });
		delete process.env.TUTOR_SCRIPT;

		await expect(
			ada.mutation(api.home.send, { threadId: visit.threadId, text: "Hi" }),
		).rejects.toThrow("Connect a model first");
		await expect(
			ada.mutation(api.lessons.send, { threadId: lesson, text: "Hi" }),
		).rejects.toThrow("Connect a model first");
		expect(await said(ada, api.home.messages, visit.threadId)).toEqual([
			["assistant", scriptedReply],
		]);
		expect(await said(ada, api.lessons.messages, lesson)).toEqual([]);
	});

	test("only the owner asks again, and an empty lesson has nothing to answer", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bo } = await signIn(t, "bo@example.test");
		const visit = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "openrouter",
		});
		const lesson = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await settle(t);

		await expect(
			bo.mutation(api.home.retry, { threadId: visit.threadId }),
		).rejects.toThrow("not yours");
		await expect(
			bo.mutation(api.lessons.retry, { threadId: lesson }),
		).rejects.toThrow("not yours");
		expect(await ada.mutation(api.lessons.retry, { threadId: lesson })).toBe(
			false,
		);
	});
});
