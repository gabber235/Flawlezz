import { describe, expect, test } from "bun:test";
import type { Setup } from "@flawlezz/protocol";
import { explainFailure } from "./ai-setup.ts";
import { setupWhere, testAi } from "./test-support.ts";

const signedIn = (setup: Setup) => setup.ai.status === "connected";
const asking = (kind: string) => (setup: Setup) => setup.ai.status === "unconnected" && setup.ai.signIn?.ask?.kind === kind;
const idle = (setup: Setup) => setup.ai.status === "unconnected" && setup.ai.signIn === undefined;

describe("AI setup", () => {
  test("offers every provider with its ways to sign in, by name", async () => {
    const { ai } = await testAi();
    expect(ai.setup.providers).toEqual([
      { id: "bedrock", name: "Amazon Bedrock", signIn: [{ method: "key", label: "AWS credentials" }] },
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
    expect(ai.setup.ai).toEqual({ status: "unconnected" });
    expect(ai.tutorModel()).toBeUndefined();
  });

  test("starts connected with what was chosen before, without going online", async () => {
    const { ai, checked } = await testAi({ connected: true });
    expect(ai.setup.ai).toEqual({
      status: "connected",
      provider: "openrouter",
      providerName: "OpenRouter",
      model: { id: "tutor", name: "Test Tutor" },
      models: [
        { id: "tutor", name: "Test Tutor" },
        { id: "other", name: "Other Model" },
      ],
    });
    expect(checked).toEqual([]);
    expect(ai.tutorModel()).toBeDefined();
  });

  test("a pasted key is asked for, checked on the default model, and kept", async () => {
    const { ai, keychain, settings, checked } = await testAi();
    const ask = setupWhere(ai, asking("secret"));
    expect(await ai.execute({ type: "sign-in", provider: "openrouter", method: "key" })).toEqual({ ok: true });
    expect((await ask).ai).toMatchObject({ status: "unconnected", signIn: { method: "key", phase: "waiting", ask: { kind: "secret" } } });

    const connected = setupWhere(ai, signedIn);
    expect(await ai.execute({ type: "answer-sign-in", text: "  sk-or-good  " })).toEqual({ ok: true });
    expect((await connected).ai).toMatchObject({ model: { id: "tutor" } });
    expect(checked).toEqual(["tutor"]);
    expect(JSON.parse(keychain.entries.get("openrouter")!)).toEqual({ type: "api_key", key: "sk-or-good" });
    expect(settings.current()).toMatchObject({ ai: { provider: "openrouter", model: "tutor" } });
  });

  test("a key that fails its check is not kept, and the learner is told why", async () => {
    const { ai, keychain, settings } = await testAi({ rejectKeys: true });
    const ask = setupWhere(ai, asking("secret"));
    await ai.execute({ type: "sign-in", provider: "openrouter", method: "key" });
    await ask;
    const failed = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.problem !== undefined);
    await ai.execute({ type: "answer-sign-in", text: "sk-or-bad" });
    expect((await failed).ai).toEqual({ status: "unconnected", problem: "OpenRouter did not accept that key." });
    expect(keychain.entries.size).toBe(0);
    expect(settings.current().ai).toBeUndefined();
  });

  test("account sign in shows the page to open and finishes when the browser comes back", async () => {
    const { ai, browser, keychain } = await testAi();
    const waiting = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.signIn?.browserUrl !== undefined && setup.ai.signIn.ask !== undefined);
    await ai.execute({ type: "sign-in", provider: "openrouter", method: "account" });
    expect((await waiting).ai).toMatchObject({ signIn: { method: "account", browserUrl: "https://openrouter.test/auth", ask: { kind: "code" } } });

    const connected = setupWhere(ai, signedIn);
    browser.finish("sk-or-from-browser");
    await connected;
    expect(JSON.parse(keychain.entries.get("openrouter")!)).toMatchObject({ type: "oauth", access: "sk-or-from-browser" });
  });

  test("sign in gets the same installation id every time, kept in settings", async () => {
    const { ai, deviceIds, settings } = await testAi();
    for (let attempt = 0; attempt < 2; attempt++) {
      const asked = setupWhere(ai, asking("code"));
      await ai.execute({ type: "sign-in", provider: "openrouter", method: "account" });
      await asked;
      const cancelled = setupWhere(ai, idle);
      await ai.execute({ type: "cancel-sign-in" });
      await cancelled;
    }
    expect(deviceIds[0]).toMatch(/^[0-9a-f-]{36}$/);
    expect(deviceIds[1]).toBe(deviceIds[0]);
    expect(settings.current().deviceId).toBe(deviceIds[0]);
  });

  test("relays several questions, a choice and then a key, for providers that need them", async () => {
    const { ai, keychain } = await testAi();
    const choice = setupWhere(ai, asking("select"));
    await ai.execute({ type: "sign-in", provider: "bedrock", method: "key" });
    expect((await choice).ai).toMatchObject({
      signIn: { ask: { kind: "select", message: "Region", options: [{ id: "eu", label: "Europe" }, { id: "us", label: "United States" }] } },
    });
    const secret = setupWhere(ai, asking("secret"));
    await ai.execute({ type: "answer-sign-in", text: "eu" });
    await secret;
    const connected = setupWhere(ai, signedIn);
    await ai.execute({ type: "answer-sign-in", text: "AKIA-test" });
    await connected;
    expect(JSON.parse(keychain.entries.get("bedrock")!)).toEqual({ type: "api_key", key: "AKIA-test", env: { AWS_REGION: "eu" } });
  });

  test("a provider without a default connects without a model, and the learner picks one", async () => {
    const { ai, settings, checked } = await testAi();
    await ai.execute({ type: "sign-in", provider: "bedrock", method: "key" });
    await setupWhere(ai, asking("select"));
    await ai.execute({ type: "answer-sign-in", text: "us" });
    await setupWhere(ai, asking("secret"));
    const connected = setupWhere(ai, signedIn);
    await ai.execute({ type: "answer-sign-in", text: "AKIA-test" });

    expect((await connected).ai).toEqual({ status: "connected", provider: "bedrock", providerName: "Amazon Bedrock", models: [{ id: "claude", name: "Claude on Bedrock" }] });
    expect(checked).toEqual([]);
    expect(ai.tutorModel()).toBeUndefined();

    expect(await ai.execute({ type: "choose-model", model: "claude" })).toEqual({ ok: true });
    expect(ai.setup.ai).toMatchObject({ model: { id: "claude", name: "Claude on Bedrock" } });
    expect(settings.current().ai).toEqual({ provider: "bedrock", model: "claude" });
    expect(ai.tutorModel()).toBeDefined();
  });

  test("choosing a model needs a connection and a model the provider has", async () => {
    const unconnected = await testAi();
    expect(await unconnected.ai.execute({ type: "choose-model", model: "tutor" })).toMatchObject({ ok: false, error: { code: "not-connected" } });
    const { ai } = await testAi({ connected: true });
    expect(await ai.execute({ type: "choose-model", model: "gpt-9" })).toMatchObject({ ok: false, error: { code: "unknown-model" } });
    expect(await ai.execute({ type: "choose-model", model: "other" })).toEqual({ ok: true });
    expect(ai.setup.ai).toMatchObject({ model: { id: "other" } });
  });

  test("refuses unknown providers and sign in methods a provider lacks", async () => {
    const { ai } = await testAi();
    expect(await ai.execute({ type: "sign-in", provider: "acme", method: "key" })).toMatchObject({ ok: false, error: { code: "unknown-provider" } });
    expect(await ai.execute({ type: "sign-in", provider: "bedrock", method: "account" })).toMatchObject({ ok: false, error: { code: "invalid-command" } });
  });

  test("cancelling a sign in leaves no problem behind", async () => {
    const { ai } = await testAi();
    const ask = setupWhere(ai, asking("code"));
    await ai.execute({ type: "sign-in", provider: "openrouter", method: "account" });
    await ask;
    const cancelled = setupWhere(ai, idle);
    expect(await ai.execute({ type: "cancel-sign-in" })).toEqual({ ok: true });
    expect((await cancelled).ai).toEqual({ status: "unconnected" });
  });

  test("one sign in at a time, and only answers that were asked for", async () => {
    const { ai } = await testAi();
    expect(await ai.execute({ type: "answer-sign-in", text: "sk" })).toMatchObject({ ok: false, error: { code: "nothing-to-answer" } });
    await ai.execute({ type: "sign-in", provider: "openrouter", method: "key" });
    expect(await ai.execute({ type: "sign-in", provider: "openrouter", method: "account" })).toMatchObject({ ok: false, error: { code: "busy" } });
  });

  test("disconnecting forgets the credential and the choice", async () => {
    const { ai, keychain, settings } = await testAi({ connected: true });
    expect(await ai.execute({ type: "disconnect" })).toEqual({ ok: true });
    expect(ai.setup.ai).toEqual({ status: "unconnected" });
    expect(keychain.entries.size).toBe(0);
    expect(settings.current().ai).toBeUndefined();
    expect(settings.current().deviceId).toBeDefined();
    expect(ai.tutorModel()).toBeUndefined();
  });
});

describe("explainFailure", () => {
  test.each([
    ["401 Unauthorized", "Acme did not accept that key."],
    ["Invalid API key provided", "Acme did not accept that key."],
    ["402 Insufficient credits", "Acme accepted the key, but the account has no credit left."],
    ["fetch failed", "Could not reach Acme. Check the internet connection and try again."],
    ["model overloaded\nretry later", "Acme said: model overloaded"],
    ["", "Acme did not answer. Try again in a moment."],
  ])("explains %j", (message, expected) => {
    expect(explainFailure("Acme", message).message).toBe(expected);
  });
});
