import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage, fauxText, fauxThinking, fauxToolCall } from "@earendil-works/pi-ai";
import { Type } from "typebox";
import type { Message } from "../model.ts";
import { scriptedModel } from "../test-support.ts";
import { runTurn, type TurnEvent, type TutorTool } from "./loop.ts";

const echo: TutorTool = {
  definition: { name: "echo", description: "Echo text", parameters: Type.Object({ text: Type.String() }) },
  activity: "reading",
  run: async (args) => `echo:${(args as { text: string }).text}`,
};
const broken: TutorTool = {
  definition: { name: "broken", description: "Always fails", parameters: Type.Object({}) },
  activity: "remembering",
  run: async () => {
    throw new Error("disk full");
  },
};

async function collect(model: ReturnType<typeof scriptedModel>["model"], signal = new AbortController().signal) {
  const messages: Message[] = [{ role: "user", content: "hi", timestamp: 1 }];
  const events: TurnEvent[] = [];
  for await (const e of runTurn({ model, systemPrompt: "rules", tools: [echo, broken], messages, signal })) events.push(e);
  return { messages, events };
}
const results = (messages: Message[]) => messages.filter((m) => m.role === "toolResult");

describe("runTurn", () => {
  test("streams the reply and appends it to the messages", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([fauxAssistantMessage([fauxText("Hello there")])]);
    const { messages, events } = await collect(model);
    expect(events.filter((e) => e.type === "text").map((e) => (e as { delta: string }).delta).join("")).toBe("Hello there");
    expect(messages.at(-1)?.role).toBe("assistant");
    expect(events.at(-1)).toEqual({ type: "ended", outcome: "finished" });
  });

  test("runs a tool, reports its activity, and continues with the result", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([
      fauxAssistantMessage([fauxToolCall("echo", { text: "a" })], { stopReason: "toolUse" }),
      fauxAssistantMessage([fauxText("done")]),
    ]);
    const { messages, events } = await collect(model);
    expect(events).toContainEqual({ type: "busy", activity: "reading" });
    const [result] = results(messages);
    expect(result).toMatchObject({ toolName: "echo", isError: false, content: [{ type: "text", text: "echo:a" }] });
    expect(messages.at(-1)?.role).toBe("assistant");
  });

  test("live events say the tutor is busy but never carry its thinking", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([fauxAssistantMessage([fauxThinking("the answer is 42"), fauxText("What do you think?")])]);
    const { events } = await collect(model);
    expect(events).toContainEqual({ type: "busy", activity: "thinking" });
    expect(JSON.stringify(events.filter((e) => e.type !== "stored"))).not.toContain("42");
  });

  test("a failing tool becomes an error result the model can react to", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([
      fauxAssistantMessage([fauxToolCall("broken", {})], { stopReason: "toolUse" }),
      fauxAssistantMessage([fauxText("sorry")]),
    ]);
    const { messages, events } = await collect(model);
    expect(results(messages)[0]).toMatchObject({ isError: true, content: [{ text: "disk full" }] });
    expect(events.at(-1)).toEqual({ type: "ended", outcome: "finished" });
  });

  test("an unknown tool or invalid arguments become error results", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([
      fauxAssistantMessage([fauxToolCall("nope", {}), fauxToolCall("echo", {})], { stopReason: "toolUse" }),
      fauxAssistantMessage([fauxText("ok")]),
    ]);
    const { messages } = await collect(model);
    expect(results(messages).map((m) => (m as { isError: boolean }).isError)).toEqual([true, true]);
  });

  test("a model failure ends the turn and leaves no partial reply behind", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses([]);
    const { messages, events } = await collect(model);
    expect(messages).toHaveLength(1);
    expect(events.at(-1)).toMatchObject({ type: "ended", outcome: "failed" });
  });

  test("stopping ends the turn without storing the partial reply", async () => {
    const { faux, model } = scriptedModel({ tokensPerSecond: 20 });
    faux.setResponses([fauxAssistantMessage([fauxText("a long reply ".repeat(40))])]);
    const abort = new AbortController();
    const messages: Message[] = [{ role: "user", content: "hi", timestamp: 1 }];
    const events: TurnEvent[] = [];
    for await (const e of runTurn({ model, systemPrompt: "rules", tools: [], messages, signal: abort.signal })) {
      events.push(e);
      if (e.type === "text") abort.abort();
    }
    expect(messages).toHaveLength(1);
    expect(events.at(-1)).toEqual({ type: "ended", outcome: "stopped" });
  });

  test("a model that keeps calling tools is cut off", async () => {
    const { faux, model } = scriptedModel();
    faux.setResponses(Array.from({ length: 60 }, () => fauxAssistantMessage([fauxToolCall("echo", { text: "x" })], { stopReason: "toolUse" })));
    const { events } = await collect(model);
    expect(events.at(-1)).toMatchObject({ type: "ended", outcome: "failed" });
  });
});
