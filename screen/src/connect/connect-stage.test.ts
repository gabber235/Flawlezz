import { describe, expect, test } from "bun:test";
import { connectStage } from "./connect-stage.ts";

describe("connectStage", () => {
  test("offers the choices when nothing is happening", () => {
    expect(connectStage({ status: "unconnected" })).toEqual({ stage: "choose" });
    expect(connectStage({ status: "unconnected", problem: "OpenRouter did not accept that key." })).toEqual({
      stage: "choose",
      problem: "OpenRouter did not accept that key.",
    });
  });

  test("waits on the browser, with the paste fallback once it is asked", () => {
    const signIn = { provider: "openrouter", method: "browser", phase: "waiting" } as const;
    expect(connectStage({ status: "unconnected", signIn })).toEqual({ stage: "browser" });
    expect(connectStage({ status: "unconnected", signIn: { ...signIn, browserUrl: "https://openrouter.ai/auth?x" } })).toEqual({
      stage: "browser",
      url: "https://openrouter.ai/auth?x",
    });
    expect(
      connectStage({ status: "unconnected", signIn: { ...signIn, browserUrl: "https://openrouter.ai/auth?x", ask: { kind: "code", message: "Paste" } } }),
    ).toEqual({ stage: "browser", url: "https://openrouter.ai/auth?x", canPaste: true });
  });

  test("asks for a key only once the engine asks", () => {
    const signIn = { provider: "openrouter", method: "key", phase: "waiting" } as const;
    expect(connectStage({ status: "unconnected", signIn })).toEqual({ stage: "starting" });
    expect(connectStage({ status: "unconnected", signIn: { ...signIn, ask: { kind: "secret", message: "Enter key" } } })).toEqual({ stage: "key" });
  });

  test("shows the check, whichever way the key came", () => {
    expect(connectStage({ status: "unconnected", signIn: { provider: "openrouter", method: "browser", phase: "checking" } })).toEqual({ stage: "checking" });
    expect(connectStage({ status: "unconnected", signIn: { provider: "openrouter", method: "key", phase: "checking" } })).toEqual({ stage: "checking" });
  });
});
