// The learner hears why their provider would not answer, and nothing the provider said.

import { afterEach, beforeEach, expect, test } from "bun:test";
import { api } from "../convex/_generated/api.js";
import { signIn, testBackend } from "./setup.ts";

const realFetch = globalThis.fetch;

beforeEach(() => {
	delete process.env.TUTOR_SCRIPT;
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
});
afterEach(() => {
	globalThis.fetch = realFetch;
	process.env.TUTOR_SCRIPT = "1";
});

const anthropic = (type: string, message: string) => ({
	type: "error",
	error: { type, message },
});
const openai = (code: string, message: string) => ({
	error: { message, type: code, code },
});
const google = (status: string, message: string) => ({
	error: { code: 400, message, status },
});

const cases = [
	["anthropic", 401, anthropic("authentication_error", "secret detail"), "key"],
	[
		"google",
		400,
		google("INVALID_ARGUMENT", "API key not valid. secret detail"),
		"key",
	],
	[
		"anthropic",
		400,
		anthropic(
			"invalid_request_error",
			"Your credit balance is too low. secret detail",
		),
		"credit",
	],
	["openai", 429, openai("insufficient_quota", "secret detail"), "credit"],
	["openrouter", 402, openai("402", "secret detail"), "credit"],
	["anthropic", 403, anthropic("permission_error", "secret detail"), "model"],
	["openai", 404, openai("model_not_found", "secret detail"), "model"],
	["anthropic", 429, anthropic("rate_limit_error", "secret detail"), "busy"],
	["anthropic", 529, anthropic("overloaded_error", "secret detail"), "outage"],
	["anthropic", 400, anthropic("invalid_request_error", "secret detail"), null],
] as const;

for (const [provider, status, body, refusal] of cases) {
	test(`${provider} answering ${status} is shown as ${refusal}`, async () => {
		globalThis.fetch = (async () =>
			// No wait before the Agent tries again.
			Response.json(body, {
				status,
				headers: { "retry-after-ms": "1" },
			})) as unknown as typeof fetch;
		const t = await testBackend();
		const { as } = await signIn(t, "ada@example.test");
		await as.mutation(api.profile.setHelpers, { on: false });
		await as.action(api.keys.save, {
			provider,
			key: "sk-test-0123456789abcdef0123456789",
		});
		const threadId = await as.mutation(api.lessons.start, { provider });
		await as.mutation(api.lessons.send, { threadId, text: "Hi" });
		let shown = await as.query(api.lessons.messages, {
			threadId,
			paginationOpts: { numItems: 20, cursor: null },
		});
		for (let i = 0; i < 200 && shown.page.at(-1)?.status !== "failed"; i++) {
			await Bun.sleep(20);
			shown = await as.query(api.lessons.messages, {
				threadId,
				paginationOpts: { numItems: 20, cursor: null },
			});
		}
		expect(shown.page.at(-1)?.status).toBe("failed");
		expect(shown.refusal).toBe(refusal);
		expect(JSON.stringify(shown)).not.toContain("secret detail");
		// After an outage the Agent tries again by itself, half a minute later. That must not reach
		// the scripted tutor of a later test.
		await as.mutation(api.lessons.stop, { threadId });
		await t.finishInProgressScheduledFunctions();
	}, 15_000);
}
