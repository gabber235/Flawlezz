import { beforeAll, describe, expect, test } from "bun:test";
import { api } from "../convex/_generated/api.js";
import { seal, unseal } from "../convex/seal.ts";
import { signIn, testBackend } from "./setup.ts";

const secret = btoa(
	String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
);
const anthropicKey = "sk-ant-api03-learner-own-key-AbCd";

beforeAll(() => {
	process.env.KEYS_SECRET = secret;
});

describe("model keys", () => {
	test("an app sees the provider and last four characters, never the key", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await ada.action(api.keys.save, {
			provider: "anthropic",
			key: anthropicKey,
		});

		expect(await ada.query(api.keys.list, {})).toEqual([
			{ provider: "anthropic", hint: "AbCd" },
		]);
		const [row] = await t.run((ctx) => ctx.db.query("modelKeys").collect());
		expect(row?.sealed).not.toContain(anthropicKey);
		expect(row?.sealed).not.toContain("learner-own-key");
	});

	test("saving again replaces the key; remove deletes it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await ada.action(api.keys.save, {
			provider: "openai",
			key: "sk-first-key-1111",
		});
		await ada.action(api.keys.save, {
			provider: "openai",
			key: "sk-second-key-2222",
		});
		expect(await ada.query(api.keys.list, {})).toEqual([
			{ provider: "openai", hint: "2222" },
		]);

		await ada.mutation(api.keys.remove, { provider: "openai" });
		expect(await ada.query(api.keys.list, {})).toEqual([]);
	});

	test("each learner sees only their own keys", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bo } = await signIn(t, "bo@example.test");
		await ada.action(api.keys.save, {
			provider: "google",
			key: "AIza-ada-key-0000",
		});

		expect(await bo.query(api.keys.list, {})).toEqual([]);
		await bo.mutation(api.keys.remove, { provider: "google" });
		expect(await ada.query(api.keys.list, {})).toHaveLength(1);
	});

	test("saving needs a signed in learner and something key shaped", async () => {
		const t = await testBackend();
		await expect(
			t.action(api.keys.save, { provider: "anthropic", key: anthropicKey }),
		).rejects.toThrow("Sign in first");
		const { as: ada } = await signIn(t, "ada@example.test");
		await expect(
			ada.action(api.keys.save, { provider: "anthropic", key: "my key here" }),
		).rejects.toThrow("does not look like an API key");
	});

	test("after sign out the old token no longer reaches the keys", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.action(api.keys.save, {
			provider: "anthropic",
			key: anthropicKey,
		});
		await ada.signOut();

		await expect(ada.as.query(api.keys.list, {})).rejects.toThrow(
			"Sign in first",
		);
		await expect(
			ada.as.mutation(api.keys.remove, { provider: "anthropic" }),
		).rejects.toThrow("Sign in first");
		await expect(
			ada.as.action(api.keys.save, {
				provider: "anthropic",
				key: "sk-ant-api03-someone-else",
			}),
		).rejects.toThrow("Sign in first");
	});
});

describe("seal", () => {
	test("a sealed key opens only for the owner and provider it was sealed for", async () => {
		const sealed = await seal(secret, "user-ada", "anthropic", anthropicKey);
		expect(await unseal(secret, "user-ada", "anthropic", sealed)).toBe(
			anthropicKey,
		);
		await expect(
			unseal(secret, "user-bo", "anthropic", sealed),
		).rejects.toThrow();
		await expect(
			unseal(secret, "user-ada", "openai", sealed),
		).rejects.toThrow();
	});

	test("sealing the same key twice gives different text", async () => {
		expect(await seal(secret, "u", "openai", "sk-same")).not.toBe(
			await seal(secret, "u", "openai", "sk-same"),
		);
	});
});
