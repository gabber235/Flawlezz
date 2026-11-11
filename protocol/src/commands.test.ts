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

  test.each([
    ["an unknown type", { type: "explode", conversationId: "main" }],
    ["a missing conversation", { type: "say", text: "hello" }],
    ["blank text", { type: "say", conversationId: "main", text: "   " }],
    ["a non object", "say hello"],
    ["extra fields", { type: "stop", conversationId: "main", force: true }],
  ])("rejects %s", (_name, input) => {
    expect(parseCommand(input).ok).toBe(false);
  });
});
