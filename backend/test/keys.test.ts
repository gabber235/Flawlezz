import { beforeAll, describe, expect, test } from "bun:test";
import { convexTest } from "convex-test";
import { api, internal } from "../convex/_generated/api.js";
import schema from "../convex/schema.ts";
import { seal, unseal } from "../convex/seal.ts";

// convex-test finds the functions through a module map; Vite builds it with import.meta.glob,
// under Bun a glob over the folder does the same.
const root = new URL("../convex/", import.meta.url).pathname;
const modules: Record<string, () => Promise<unknown>> = {};
for (const file of new Bun.Glob("**/*.{ts,js}").scanSync(root)) {
	if (!file.endsWith(".d.ts"))
		modules[`../convex/${file}`] = () => import(root + file);
}

const secret = btoa(
	String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
);
const anthropicKey = "sk-ant-api03-learner-own-key-AbCd";

beforeAll(() => {
	process.env.KEYS_SECRET = secret;
});

describe("model keys", () => {
	test("an app sees the provider and last four characters, never the key", async () => {
		const t = convexTest(schema, modules);
		const ada = t.withIdentity({ subject: "user-ada" });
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

	test("the backend opens the key for its owner", async () => {
		const t = convexTest(schema, modules);
		await t
			.withIdentity({ subject: "user-ada" })
			.action(api.keys.save, { provider: "anthropic", key: anthropicKey });

		expect(
			await t.action(internal.keys.open, {
				userId: "user-ada",
				provider: "anthropic",
			}),
		).toBe(anthropicKey);
		expect(
			await t.action(internal.keys.open, {
				userId: "user-bo",
				provider: "anthropic",
			}),
		).toBeNull();
	});

	test("saving again replaces the key; remove deletes it", async () => {
		const t = convexTest(schema, modules);
		const ada = t.withIdentity({ subject: "user-ada" });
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
		const t = convexTest(schema, modules);
		await t
			.withIdentity({ subject: "user-ada" })
			.action(api.keys.save, { provider: "google", key: "AIza-ada-key-0000" });

		expect(
			await t.withIdentity({ subject: "user-bo" }).query(api.keys.list, {}),
		).toEqual([]);
		await t.withIdentity({ subject: "user-bo" }).mutation(api.keys.remove, {
			provider: "google",
		});
		expect(
			await t.withIdentity({ subject: "user-ada" }).query(api.keys.list, {}),
		).toHaveLength(1);
	});

	test("saving needs a signed in learner and something key shaped", async () => {
		const t = convexTest(schema, modules);
		await expect(
			t.action(api.keys.save, { provider: "anthropic", key: anthropicKey }),
		).rejects.toThrow("Sign in first");
		await expect(
			t
				.withIdentity({ subject: "user-ada" })
				.action(api.keys.save, { provider: "anthropic", key: "my key here" }),
		).rejects.toThrow("does not look like an API key");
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
