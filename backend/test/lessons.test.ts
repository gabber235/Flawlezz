import { beforeEach, describe, expect, test } from "bun:test";
import { api } from "../convex/_generated/api.js";
import { scriptedReply } from "../convex/tutor.ts";
import { signIn, testBackend } from "./setup.ts";

const page = { numItems: 20, cursor: null };

beforeEach(() => {
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	delete process.env.TUTOR_SCRIPT;
});

describe("lessons", () => {
	test("a lesson needs a connected model", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await expect(
			ada.mutation(api.lessons.start, { provider: "anthropic" }),
		).rejects.toThrow("Connect a model first");

		await ada.action(api.keys.save, {
			provider: "anthropic",
			key: "sk-ant-api03-ada-own-key",
		});
		expect(
			await ada.mutation(api.lessons.start, { provider: "anthropic" }),
		).toBeString();
	});

	test("the tutor's reply is saved after the learner's message", async () => {
		process.env.TUTOR_SCRIPT = "1";
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});

		await ada.mutation(api.lessons.send, {
			threadId,
			text: "I want to understand how routers forget",
		});
		// The reply job is scheduled at once; the scripted model streams on real timers.
		await Bun.sleep(10);
		await t.finishInProgressScheduledFunctions();

		const { page: messages } = await ada.query(api.lessons.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(
			messages.map((m: { role: string; text: string }) => [m.role, m.text]),
		).toEqual([
			["user", "I want to understand how routers forget"],
			["assistant", scriptedReply],
		]);
	});

	test("nobody reads or writes someone else's lesson", async () => {
		process.env.TUTOR_SCRIPT = "1";
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { as: bo } = await signIn(t, "bo@example.test");
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openai",
		});

		await expect(
			bo.query(api.lessons.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("not yours");
		await expect(
			bo.mutation(api.lessons.send, { threadId, text: "hello" }),
		).rejects.toThrow("not yours");
		await expect(
			t.mutation(api.lessons.send, { threadId, text: "hello" }),
		).rejects.toThrow("Sign in first");
		await ada.signOut();
		await expect(
			ada.as.query(api.lessons.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("Sign in first");
	});
});
