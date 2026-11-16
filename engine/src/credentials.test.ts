import { describe, expect, test } from "bun:test";
import type { Credential } from "@earendil-works/pi-ai";
import { keychainCredentials } from "./credentials.ts";
import { memoryKeychain } from "./test-support.ts";

const key = (value: string): Credential => ({ type: "api_key", key: value });

describe("keychainCredentials", () => {
	test("keeps a credential in the keychain, not in memory", async () => {
		const keychain = memoryKeychain();
		await keychainCredentials({ keychain, providerIds: ["openrouter"] }).modify(
			"openrouter",
			async () => key("sk-1"),
		);

		const fresh = keychainCredentials({
			keychain,
			providerIds: ["openrouter"],
		});
		expect(await fresh.read("openrouter")).toEqual(key("sk-1"));
		expect(await fresh.list()).toEqual([
			{ providerId: "openrouter", type: "api_key" },
		]);
	});

	test("serializes writes so each one sees the last", async () => {
		const store = keychainCredentials({
			keychain: memoryKeychain(),
			providerIds: ["openrouter"],
		});
		const append = (suffix: string) =>
			store.modify("openrouter", async (current) => {
				await Bun.sleep(1);
				return key(
					`${current?.type === "api_key" ? current.key : ""}${suffix}`,
				);
			});
		await Promise.all([append("a"), append("b"), append("c")]);
		expect(await store.read("openrouter")).toEqual(key("abc"));
	});

	test("a write that returns nothing leaves the credential as it was", async () => {
		const store = keychainCredentials({
			keychain: memoryKeychain(),
			providerIds: ["openrouter"],
		});
		await store.modify("openrouter", async () => key("sk-1"));
		expect(await store.modify("openrouter", async () => undefined)).toEqual(
			key("sk-1"),
		);
	});

	test("a failed write does not block the next one", async () => {
		const store = keychainCredentials({
			keychain: memoryKeychain(),
			providerIds: ["openrouter"],
		});
		await expect(
			store.modify("openrouter", async () =>
				Promise.reject(new Error("refresh failed")),
			),
		).rejects.toThrow("refresh failed");
		expect(await store.modify("openrouter", async () => key("sk-2"))).toEqual(
			key("sk-2"),
		);
	});

	test("delete removes it", async () => {
		const store = keychainCredentials({
			keychain: memoryKeychain(),
			providerIds: ["openrouter"],
		});
		await store.modify("openrouter", async () => key("sk-1"));
		await store.delete("openrouter");
		expect(await store.read("openrouter")).toBeUndefined();
		expect(await store.list()).toEqual([]);
	});

	test("an unreadable entry counts as missing", async () => {
		const keychain = memoryKeychain();
		await keychain.set({
			service: "app.flawlezz",
			name: "openrouter",
			value: "not json",
		});
		expect(
			await keychainCredentials({ keychain, providerIds: ["openrouter"] }).read(
				"openrouter",
			),
		).toBeUndefined();
	});
});
