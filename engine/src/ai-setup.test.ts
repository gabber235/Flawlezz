import { describe, expect, test } from "bun:test";
import type { Setup } from "@flawlezz/protocol";
import { ConnectProblem, openRouterVerify } from "./ai-setup.ts";
import { setupWhere, testAi } from "./test-support.ts";

const signedIn = (setup: Setup) => setup.ai.status === "connected";
const asking = (setup: Setup) => setup.ai.status === "unconnected" && setup.ai.signIn?.ask !== undefined;

describe("AI setup", () => {
  test("starts unconnected when nothing is stored", async () => {
    const { ai } = await testAi();
    expect(ai.setup).toEqual({ ai: { status: "unconnected" } });
    expect(ai.tutorModel()).toBeUndefined();
  });

  test("starts connected with a stored credential, without going online", async () => {
    const { ai } = await testAi({ storedKey: "sk-stored" });
    expect(ai.setup).toEqual({ ai: { status: "connected", provider: "openrouter", providerName: "OpenRouter", modelName: "Test Tutor" } });
    expect(ai.tutorModel()).toBeDefined();
  });

  test("a pasted key is asked for, checked, and kept in the keychain", async () => {
    const { ai, keychain, verified } = await testAi();
    const ask = setupWhere(ai, asking);
    expect(ai.execute({ type: "sign-in", provider: "openrouter", method: "key" })).toEqual({ ok: true });
    expect((await ask).ai).toMatchObject({ status: "unconnected", signIn: { method: "key", phase: "waiting", ask: { kind: "secret" } } });

    const connected = setupWhere(ai, signedIn);
    expect(ai.execute({ type: "answer-sign-in", text: "  sk-or-good  " })).toEqual({ ok: true });
    await connected;
    expect(verified).toEqual(["sk-or-good"]);
    expect(JSON.parse(keychain.entries.get("openrouter")!)).toEqual({ type: "api_key", key: "sk-or-good" });
  });

  test("a key that fails its check is not kept, and the learner is told why", async () => {
    const { ai, keychain } = await testAi({ rejectKeys: true });
    const ask = setupWhere(ai, asking);
    ai.execute({ type: "sign-in", provider: "openrouter", method: "key" });
    await ask;
    const failed = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.problem !== undefined);
    ai.execute({ type: "answer-sign-in", text: "sk-or-bad" });
    expect((await failed).ai).toEqual({ status: "unconnected", problem: "OpenRouter did not accept that key." });
    expect(keychain.entries.size).toBe(0);
  });

  test("browser sign in shows the page to open and finishes when the browser comes back", async () => {
    const { ai, browser, keychain } = await testAi();
    const waiting = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.signIn?.browserUrl !== undefined && setup.ai.signIn.ask !== undefined);
    ai.execute({ type: "sign-in", provider: "openrouter", method: "browser" });
    expect((await waiting).ai).toMatchObject({ signIn: { method: "browser", browserUrl: "https://openrouter.test/auth", ask: { kind: "code" } } });

    const connected = setupWhere(ai, signedIn);
    browser.finish("sk-or-from-browser");
    await connected;
    expect(JSON.parse(keychain.entries.get("openrouter")!)).toMatchObject({ type: "oauth", access: "sk-or-from-browser" });
  });

  test("cancelling a sign in leaves no problem behind", async () => {
    const { ai } = await testAi();
    const ask = setupWhere(ai, asking);
    ai.execute({ type: "sign-in", provider: "openrouter", method: "browser" });
    await ask;
    const idle = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.signIn === undefined);
    expect(ai.execute({ type: "cancel-sign-in" })).toEqual({ ok: true });
    expect((await idle).ai).toEqual({ status: "unconnected" });
  });

  test("one sign in at a time, and only answers that were asked for", async () => {
    const { ai } = await testAi();
    expect(ai.execute({ type: "answer-sign-in", text: "sk" })).toMatchObject({ ok: false, error: { code: "nothing-to-answer" } });
    ai.execute({ type: "sign-in", provider: "openrouter", method: "key" });
    expect(ai.execute({ type: "sign-in", provider: "openrouter", method: "browser" })).toMatchObject({ ok: false, error: { code: "busy" } });
  });

  test("disconnecting forgets the credential", async () => {
    const { ai, keychain } = await testAi({ storedKey: "sk-stored" });
    const idle = setupWhere(ai, (setup) => setup.ai.status === "unconnected");
    expect(ai.execute({ type: "disconnect" })).toEqual({ ok: true });
    await idle;
    await Bun.sleep(0);
    expect(keychain.entries.size).toBe(0);
    expect(ai.tutorModel()).toBeUndefined();
  });
});

describe("openRouterVerify", () => {
  const respond = (status: number) => async () => new Response("{}", { status });

  test("passes a key OpenRouter knows", async () => {
    await openRouterVerify(respond(200))("sk-or-good", AbortSignal.timeout(1000));
  });

  test.each([
    [401, "OpenRouter did not accept that key."],
    [403, "OpenRouter did not accept that key."],
    [500, "Could not reach OpenRouter to check the key. Try again in a moment."],
  ])("explains HTTP %d", async (status, message) => {
    expect(openRouterVerify(respond(status))("sk-or", AbortSignal.timeout(1000))).rejects.toEqual(new ConnectProblem(message));
  });

  test("explains being offline", async () => {
    const offline = async () => Promise.reject(new TypeError("fetch failed"));
    expect(openRouterVerify(offline)("sk-or", AbortSignal.timeout(1000))).rejects.toEqual(
      new ConnectProblem("Could not reach OpenRouter to check the key. Try again in a moment."),
    );
  });
});
