import { describe, expect, test } from "bun:test";
import { parseCommand } from "./commands.ts";
import { conversationId } from "./ids.ts";

const main = conversationId("main");

describe("parseCommand", () => {
  test("accepts a say command", () => {
    expect(parseCommand({ type: "say", conversationId: "main", text: "hello" })).toEqual({
      ok: true,
      command: { type: "say", conversationId: main, text: "hello" },
    });
  });

  test("accepts a stop command", () => {
    expect(parseCommand({ type: "stop", conversationId: "main" })).toEqual({ ok: true, command: { type: "stop", conversationId: main } });
  });

  test("accepts the sign in commands", () => {
    for (const input of [
      { type: "sign-in", provider: "openrouter", method: "browser" },
      { type: "sign-in", provider: "openrouter", method: "key" },
      { type: "answer-sign-in", text: "sk-or-v1-abc" },
      { type: "cancel-sign-in" },
      { type: "disconnect" },
    ]) {
      expect(parseCommand(input)).toEqual({ ok: true, command: input as never });
    }
  });

  test("explains a bad command against the command it meant to be", () => {
    expect(parseCommand({ type: "answer-sign-in", text: " " })).toEqual({ ok: false, error: { code: "invalid-command", message: expect.stringContaining("/text") } });
    expect(parseCommand({ type: "explode" })).toEqual({ ok: false, error: { code: "invalid-command", message: 'unknown command type "explode"' } });
  });

  test.each([
    ["an unknown type", { type: "explode", conversationId: "main" }],
    ["a missing conversation", { type: "say", text: "hello" }],
    ["blank text", { type: "say", conversationId: "main", text: "   " }],
    ["a non object", "say hello"],
    ["extra fields", { type: "stop", conversationId: "main", force: true }],
    ["an unknown provider", { type: "sign-in", provider: "acme", method: "key" }],
    ["an unknown sign in method", { type: "sign-in", provider: "openrouter", method: "fax" }],
    ["a blank answer", { type: "answer-sign-in", text: "  " }],
  ])("rejects %s", (_name, input) => {
    expect(parseCommand(input).ok).toBe(false);
  });
});
