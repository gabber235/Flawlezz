import { describe, expect, test } from "bun:test";
import { explainFailure, type AiState } from "./ai-setup.ts";
import { defined, setupWhere, testAi } from "./test-support.ts";

const uuid = /^[0-9a-f-]{36}$/;
const signedIn = (provider: string) => (setup: AiState) =>
	setup.ai.connected.some((p) => p.id === provider);
const asking = (kind: string) => (setup: AiState) =>
	setup.ai.signIn?.ask?.kind === kind;
const idle = (setup: AiState) => setup.ai.signIn === undefined;
const openRouter = {
	id: "openrouter",
	name: "OpenRouter",
	models: [
		{ id: "tutor", name: "Test Tutor" },
		{ id: "other", name: "Other Model" },
	],
};
const bedrock = {
	id: "bedrock",
	name: "Amazon Bedrock",
	models: [{ id: "claude", name: "Claude on Bedrock" }],
};

/** Connects Bedrock, which asks for a region and then a key. */
async function connectBedrock(ai: Awaited<ReturnType<typeof testAi>>["ai"]) {
	await ai.execute({ type: "sign-in", provider: "bedrock", method: "key" });
	await setupWhere(ai, asking("select"));
	await ai.execute({ type: "answer-sign-in", text: "us" });
	await setupWhere(ai, asking("secret"));
	const connected = setupWhere(ai, signedIn("bedrock"));
	await ai.execute({ type: "answer-sign-in", text: "AKIA-test" });
	return connected;
}

describe("AI setup", () => {
	test("offers every provider with its ways to sign in, by name", async () => {
		const { ai } = await testAi();
		expect(ai.setup.providers).toEqual([
			{
				id: "bedrock",
				name: "Amazon Bedrock",
				signIn: [{ method: "key", label: "AWS credentials" }],
			},
			{
				id: "openrouter",
				name: "OpenRouter",
				signIn: [
					{ method: "account", label: "Sign in with OpenRouter" },
					{ method: "key", label: "OpenRouter API key" },
				],
			},
		]);
	});

	test("starts unconnected when nothing was chosen", async () => {
		const { ai } = await testAi();
		expect(ai.setup.ai).toEqual({ connected: [] });
		expect(ai.tutorModel()).toBeUndefined();
	});

	test("starts connected with what was chosen before, without going online", async () => {
		const { ai, checked } = await testAi({ connected: true });
		expect(ai.setup.ai).toEqual({
			connected: [openRouter],
			model: {
				provider: "openrouter",
				id: "tutor",
				name: "Test Tutor",
				seesImages: true,
			},
			background: {
				...{
					provider: "openrouter",
					id: "tutor",
					name: "Test Tutor",
					seesImages: true,
				},
				automatic: true,
			},
		});
		expect(checked).toEqual([]);
		expect(ai.tutorModel()).toBeDefined();
	});

	test("reads the one provider saved by earlier versions", async () => {
		const { ai } = await testAi({
			connected: true,
			savedAi: { provider: "openrouter", model: "other" },
		});
		expect(ai.setup.ai).toEqual({
			connected: [openRouter],
			model: {
				provider: "openrouter",
				id: "other",
				name: "Other Model",
				seesImages: false,
			},
			background: {
				...{
					provider: "openrouter",
					id: "other",
					name: "Other Model",
					seesImages: false,
				},
				automatic: true,
			},
		});
	});

	test("a pasted key is asked for, checked on the default model, and kept", async () => {
		const { ai, keychain, settings, checked } = await testAi();
		const ask = setupWhere(ai, asking("secret"));
		expect(
			await ai.execute({
				type: "sign-in",
				provider: "openrouter",
				method: "key",
			}),
		).toEqual({ ok: true });
		expect((await ask).ai).toMatchObject({
			connected: [],
			signIn: { method: "key", phase: "waiting", ask: { kind: "secret" } },
		});

		const connected = setupWhere(ai, signedIn("openrouter"));
		expect(
			await ai.execute({ type: "answer-sign-in", text: "  sk-or-good  " }),
		).toEqual({ ok: true });
		expect((await connected).ai).toMatchObject({ model: { id: "tutor" } });
		expect(checked).toEqual(["tutor"]);
		expect(JSON.parse(defined(keychain.entries.get("openrouter")))).toEqual({
			type: "api_key",
			key: "sk-or-good",
		});
		expect(settings.current().ai).toEqual({
			providers: ["openrouter"],
			model: { provider: "openrouter", id: "tutor" },
		});
	});

	test("a key that fails its check is not kept, and the learner is told why", async () => {
		const { ai, keychain, settings } = await testAi({ rejectKeys: true });
		const ask = setupWhere(ai, asking("secret"));
		await ai.execute({
			type: "sign-in",
			provider: "openrouter",
			method: "key",
		});
		await ask;
		const failed = setupWhere(ai, (setup) => setup.ai.problem !== undefined);
		await ai.execute({ type: "answer-sign-in", text: "sk-or-bad" });
		expect((await failed).ai).toEqual({
			connected: [],
			problem: "OpenRouter did not accept that key.",
		});
		expect(keychain.entries.size).toBe(0);
		expect(settings.current().ai).toBeUndefined();
	});

	test("account sign in shows the page to open and finishes when the browser comes back", async () => {
		const { ai, browser, keychain } = await testAi();
		const waiting = setupWhere(
			ai,
			(setup) =>
				setup.ai.signIn?.browserUrl !== undefined &&
				setup.ai.signIn.ask !== undefined,
		);
		await ai.execute({
			type: "sign-in",
			provider: "openrouter",
			method: "account",
		});
		expect((await waiting).ai).toMatchObject({
			signIn: {
				method: "account",
				browserUrl: "https://openrouter.test/auth",
				ask: { kind: "code" },
			},
		});

		const connected = setupWhere(ai, signedIn("openrouter"));
		browser.finish("sk-or-from-browser");
		await connected;
		expect(
			JSON.parse(defined(keychain.entries.get("openrouter"))),
		).toMatchObject({
			type: "oauth",
			access: "sk-or-from-browser",
		});
	});

	test("sign in gets the same installation id every time, kept in settings", async () => {
		const { ai, deviceIds, settings } = await testAi();
		for (let attempt = 0; attempt < 2; attempt++) {
			const asked = setupWhere(ai, asking("code"));
			// biome-ignore lint/performance/noAwaitInLoops: each sign in starts after the one before was cancelled.
			await ai.execute({
				type: "sign-in",
				provider: "openrouter",
				method: "account",
			});
			await asked;
			const cancelled = setupWhere(ai, idle);
			await ai.execute({ type: "cancel-sign-in" });
			await cancelled;
		}
		expect(deviceIds[0]).toMatch(uuid);
		expect(deviceIds[1]).toBe(deviceIds[0]);
		expect(settings.current().deviceId).toBe(deviceIds[0]);
	});

	test("relays several questions, a choice and then a key, for providers that need them", async () => {
		const { ai, keychain } = await testAi();
		const choice = setupWhere(ai, asking("select"));
		await ai.execute({ type: "sign-in", provider: "bedrock", method: "key" });
		expect((await choice).ai).toMatchObject({
			signIn: {
				ask: {
					kind: "select",
					message: "Region",
					options: [
						{ id: "eu", label: "Europe" },
						{ id: "us", label: "United States" },
					],
				},
			},
		});
		const secret = setupWhere(ai, asking("secret"));
		await ai.execute({ type: "answer-sign-in", text: "eu" });
		await secret;
		const connected = setupWhere(ai, signedIn("bedrock"));
		await ai.execute({ type: "answer-sign-in", text: "AKIA-test" });
		await connected;
		expect(JSON.parse(defined(keychain.entries.get("bedrock")))).toEqual({
			type: "api_key",
			key: "AKIA-test",
			// biome-ignore lint/style/useNamingConvention: an environment variable, named as AWS names it.
			env: { AWS_REGION: "eu" },
		});
	});

	test("a provider without a default connects without a model, and the learner picks one", async () => {
		const { ai, settings, checked } = await testAi();
		expect((await connectBedrock(ai)).ai).toEqual({ connected: [bedrock] });
		expect(checked).toEqual([]);
		expect(ai.tutorModel()).toBeUndefined();

		expect(
			await ai.execute({
				type: "choose-model",
				provider: "bedrock",
				model: "claude",
			}),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toMatchObject({
			model: {
				provider: "bedrock",
				id: "claude",
				name: "Claude on Bedrock",
				seesImages: true,
			},
		});
		expect(settings.current().ai).toEqual({
			providers: ["bedrock"],
			model: { provider: "bedrock", id: "claude" },
		});
		expect(ai.tutorModel()).toBeDefined();
	});

	test("a second provider joins the first, keeps the tutor's model, and offers its own models", async () => {
		const { ai, settings } = await testAi({ connected: true });
		expect((await connectBedrock(ai)).ai).toEqual({
			connected: [openRouter, bedrock],
			model: {
				provider: "openrouter",
				id: "tutor",
				name: "Test Tutor",
				seesImages: true,
			},
			background: {
				...{
					provider: "openrouter",
					id: "tutor",
					name: "Test Tutor",
					seesImages: true,
				},
				automatic: true,
			},
		});
		expect(settings.current().ai).toEqual({
			providers: ["openrouter", "bedrock"],
			model: { provider: "openrouter", id: "tutor" },
		});

		expect(
			await ai.execute({
				type: "choose-model",
				provider: "bedrock",
				model: "claude",
			}),
		).toEqual({ ok: true });
		expect(ai.setup.ai.model).toEqual({
			provider: "bedrock",
			id: "claude",
			name: "Claude on Bedrock",
			seesImages: true,
		});
	});

	test("a provider already connected is not signed in again", async () => {
		const { ai } = await testAi({ connected: true });
		expect(
			await ai.execute({
				type: "sign-in",
				provider: "openrouter",
				method: "key",
			}),
		).toMatchObject({
			ok: false,
			error: { code: "busy", message: "OpenRouter is already connected" },
		});
	});

	test("choosing a model needs its provider connected and a model the provider has", async () => {
		const unconnected = await testAi();
		expect(
			await unconnected.ai.execute({
				type: "choose-model",
				provider: "openrouter",
				model: "tutor",
			}),
		).toMatchObject({ ok: false, error: { code: "not-connected" } });
		const { ai } = await testAi({ connected: true });
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "bedrock",
				model: "claude",
			}),
		).toMatchObject({ ok: false, error: { code: "not-connected" } });
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "openrouter",
				model: "gpt-9",
			}),
		).toMatchObject({ ok: false, error: { code: "unknown-model" } });
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "openrouter",
				model: "other",
			}),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toMatchObject({
			model: { provider: "openrouter", id: "other" },
		});
	});

	test("refuses unknown providers and sign in methods a provider lacks", async () => {
		const { ai } = await testAi();
		expect(
			await ai.execute({ type: "sign-in", provider: "acme", method: "key" }),
		).toMatchObject({ ok: false, error: { code: "unknown-provider" } });
		expect(
			await ai.execute({
				type: "sign-in",
				provider: "bedrock",
				method: "account",
			}),
		).toMatchObject({ ok: false, error: { code: "invalid-command" } });
	});

	test("cancelling a sign in leaves no problem behind", async () => {
		const { ai } = await testAi();
		const ask = setupWhere(ai, asking("code"));
		await ai.execute({
			type: "sign-in",
			provider: "openrouter",
			method: "account",
		});
		await ask;
		const cancelled = setupWhere(ai, idle);
		expect(await ai.execute({ type: "cancel-sign-in" })).toEqual({ ok: true });
		expect((await cancelled).ai).toEqual({ connected: [] });
	});

	test("one sign in at a time, and only answers that were asked for", async () => {
		const { ai } = await testAi();
		expect(
			await ai.execute({ type: "answer-sign-in", text: "sk" }),
		).toMatchObject({ ok: false, error: { code: "nothing-to-answer" } });
		await ai.execute({
			type: "sign-in",
			provider: "openrouter",
			method: "key",
		});
		expect(
			await ai.execute({
				type: "sign-in",
				provider: "openrouter",
				method: "account",
			}),
		).toMatchObject({ ok: false, error: { code: "busy" } });
	});

	test("disconnecting the last provider forgets the credential and the model", async () => {
		const { ai, keychain, settings } = await testAi({ connected: true });
		expect(
			await ai.execute({ type: "disconnect", provider: "openrouter" }),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toEqual({ connected: [] });
		expect(keychain.entries.size).toBe(0);
		expect(settings.current().ai).toEqual({ providers: [] });
		expect(settings.current().deviceId).toBeDefined();
		expect(ai.tutorModel()).toBeUndefined();
	});

	test("disconnecting the tutor's provider keeps the others, and the tutor waits for a model from them", async () => {
		const { ai, keychain } = await testAi({ connected: true });
		await connectBedrock(ai);
		expect(
			await ai.execute({ type: "disconnect", provider: "openrouter" }),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toEqual({ connected: [bedrock] });
		expect([...keychain.entries.keys()]).toEqual(["bedrock"]);
		expect(ai.tutorModel()).toBeUndefined();
	});

	test("disconnecting another provider leaves the tutor's model alone", async () => {
		const { ai } = await testAi({ connected: true });
		await connectBedrock(ai);
		expect(
			await ai.execute({ type: "disconnect", provider: "bedrock" }),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toEqual({
			connected: [openRouter],
			model: {
				provider: "openrouter",
				id: "tutor",
				name: "Test Tutor",
				seesImages: true,
			},
			background: {
				...{
					provider: "openrouter",
					id: "tutor",
					name: "Test Tutor",
					seesImages: true,
				},
				automatic: true,
			},
		});
	});
});

describe("explainFailure", () => {
	test.each([
		["401 Unauthorized", "Acme did not accept that key."],
		["Invalid API key provided", "Acme did not accept that key."],
		[
			"402 Insufficient credits",
			"Acme accepted the key, but the account has no credit left.",
		],
		[
			"fetch failed",
			"Could not reach Acme. Check the internet connection and try again.",
		],
		["model overloaded\nretry later", "Acme said: model overloaded"],
		["", "Acme did not answer. Try again in a moment."],
	])("explains %j", (message, expected) => {
		expect(explainFailure("Acme", message).message).toBe(expected);
	});
});

describe("background model", () => {
	const tutor = {
		provider: "openrouter",
		id: "tutor",
		name: "Test Tutor",
		seesImages: true,
	};
	const other = {
		provider: "openrouter",
		id: "other",
		name: "Other Model",
		seesImages: false,
	};
	const claude = {
		provider: "bedrock",
		id: "claude",
		name: "Claude on Bedrock",
		seesImages: true,
	};
	const count = (ai: Awaited<ReturnType<typeof testAi>>["ai"]) =>
		ai.backgroundModels().length;

	test("starts as the provider's fast model, with the tutor's model to fall back on", async () => {
		const { ai } = await testAi({
			connected: true,
			backgroundDefaults: { openrouter: ["other"] },
		});
		expect(ai.setup.ai.background).toEqual({ ...other, automatic: true });
		expect(count(ai)).toBe(2);
	});

	test("falls back through every fast model of the provider before the tutor's", async () => {
		const { ai } = await testAi({
			connected: true,
			backgroundDefaults: { openrouter: ["other", "tutor"] },
		});
		expect(ai.setup.ai.background).toEqual({ ...other, automatic: true });
		expect(count(ai)).toBe(2);
	});

	test("is the tutor's model when the provider has no fast model", async () => {
		const { ai } = await testAi({ connected: true });
		expect(ai.setup.ai.background).toEqual({ ...tutor, automatic: true });
		expect(count(ai)).toBe(1);
	});

	test("is missing while unconnected", async () => {
		const { ai } = await testAi();
		expect(ai.setup.ai.background).toBeUndefined();
		expect(count(ai)).toBe(0);
	});

	test("the learner picks it on any connected provider, and the tutor keeps its model", async () => {
		const { ai, settings } = await testAi({
			connected: true,
			backgroundDefaults: { openrouter: ["other"] },
		});
		await connectBedrock(ai);
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "bedrock",
				model: "claude",
				role: "background",
			}),
		).toEqual({ ok: true });
		expect(ai.setup.ai).toMatchObject({ model: tutor, background: claude });
		expect(ai.setup.ai.background?.automatic).toBeUndefined();
		expect(count(ai)).toBe(3);
		expect(settings.current().ai).toEqual({
			providers: ["openrouter", "bedrock"],
			model: { provider: "openrouter", id: "tutor" },
			background: { provider: "bedrock", id: "claude" },
		});
	});

	test("a picked background model stays when the tutor's model changes", async () => {
		const { ai } = await testAi({ connected: true });
		await ai.execute({
			type: "choose-model",
			provider: "openrouter",
			model: "other",
			role: "background",
		});
		await ai.execute({
			type: "choose-model",
			provider: "openrouter",
			model: "other",
		});
		expect(ai.setup.ai).toMatchObject({ model: other, background: other });
		await ai.execute({
			type: "choose-model",
			provider: "openrouter",
			model: "tutor",
			role: "tutor",
		});
		expect(ai.setup.ai).toMatchObject({ model: tutor, background: other });
	});

	test("comes back after a restart", async () => {
		const { ai } = await testAi({
			connected: true,
			savedAi: {
				providers: ["openrouter"],
				model: { provider: "openrouter", id: "tutor" },
				background: { provider: "openrouter", id: "other" },
			},
		});
		expect(ai.setup.ai.background).toEqual(other);
		expect(count(ai)).toBe(2);
	});

	test("the learner can hand it back to the app's own choice", async () => {
		const { ai, settings } = await testAi({
			connected: true,
			backgroundDefaults: { openrouter: ["other"] },
		});
		await ai.execute({
			type: "choose-model",
			provider: "openrouter",
			model: "tutor",
			role: "background",
		});
		expect(await ai.execute({ type: "reset-background-model" })).toEqual({
			ok: true,
		});
		expect(ai.setup.ai.background).toEqual({ ...other, automatic: true });
		expect(settings.current().ai).toEqual({
			providers: ["openrouter"],
			model: { provider: "openrouter", id: "tutor" },
		});
	});

	test("goes back to the default when its provider is disconnected", async () => {
		const { ai, settings } = await testAi({
			connected: true,
			backgroundDefaults: { openrouter: ["other"] },
		});
		await connectBedrock(ai);
		await ai.execute({
			type: "choose-model",
			provider: "bedrock",
			model: "claude",
			role: "background",
		});
		await ai.execute({ type: "disconnect", provider: "bedrock" });
		expect(ai.setup.ai.background).toEqual({ ...other, automatic: true });
		expect(settings.current().ai).toEqual({
			providers: ["openrouter"],
			model: { provider: "openrouter", id: "tutor" },
		});
	});

	test("needs its provider connected and a model the provider has", async () => {
		const { ai } = await testAi({ connected: true });
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "bedrock",
				model: "claude",
				role: "background",
			}),
		).toMatchObject({ ok: false, error: { code: "not-connected" } });
		expect(
			await ai.execute({
				type: "choose-model",
				provider: "openrouter",
				model: "gpt-9",
				role: "background",
			}),
		).toMatchObject({ ok: false, error: { code: "unknown-model" } });
	});
});
