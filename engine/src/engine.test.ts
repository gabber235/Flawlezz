import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage } from "@earendil-works/pi-ai/providers/faux";
import { conversationId, type ConversationEvent } from "@flawlezz/protocol";
import { createEngine } from "./engine.ts";
import { fauxTutorModel, nextEvent } from "./test-support.ts";

const main = conversationId("main");

describe("engine", () => {
  test("a say command adds the learner message and streams the tutor reply", async () => {
    const { model } = fauxTutorModel([fauxAssistantMessage("Hello there!")], { tokenSize: { min: 1, max: 2 } });
    const engine = createEngine({ model });
    const events: ConversationEvent[] = [];
    engine.subscribe(main, (event) => events.push(event));

    const completed = nextEvent(engine, main, "message-completed");
    expect(await engine.execute({ type: "say", conversationId: main, text: "hi" })).toEqual({ ok: true });
    await completed;

    expect(engine.conversation(main)?.messages.map((m) => [m.role, m.status, m.parts])).toEqual([
      ["learner", "complete", [{ kind: "text", text: "hi" }]],
      ["tutor", "complete", [{ kind: "text", text: "Hello there!" }]],
    ]);
    expect(events.filter((e) => e.type === "text-appended").length).toBeGreaterThan(1);
  });

  test("the model sees earlier finished messages as context", async () => {
    const { model, contexts } = fauxTutorModel([fauxAssistantMessage("First."), fauxAssistantMessage("Second.")]);
    const engine = createEngine({ model });

    const first = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "one" });
    await first;
    const second = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "two" });
    await second;

    expect(contexts[1]).toEqual([
      { role: "user", text: "one" },
      { role: "assistant", text: "First." },
      { role: "user", text: "two" },
    ]);
  });

  test("a failed reply is dropped with the reason, and the learner message stays", async () => {
    const { model } = fauxTutorModel([fauxAssistantMessage("", { stopReason: "error", errorMessage: "provider exploded" })]);
    const engine = createEngine({ model });

    const droppedEvent = nextEvent(engine, main, "message-dropped");
    await engine.execute({ type: "say", conversationId: main, text: "hi" });
    const dropped = await droppedEvent;

    expect(dropped).toMatchObject({ reason: "failed", detail: "provider exploded" });
    expect(engine.conversation(main)?.messages.map((m) => m.role)).toEqual(["learner"]);
  });

  test("stop drops the reply that is streaming", async () => {
    const { model } = fauxTutorModel([fauxAssistantMessage("a fairly long reply that takes its time to stream")], { tokensPerSecond: 4 });
    const engine = createEngine({ model });

    const streaming = nextEvent(engine, main, "text-appended");
    const dropped = nextEvent(engine, main, "message-dropped");
    await engine.execute({ type: "say", conversationId: main, text: "hi" });
    await streaming;
    expect(await engine.execute({ type: "stop", conversationId: main })).toEqual({ ok: true });

    expect(await dropped).toMatchObject({ reason: "stopped" });
  });

  test("a second say while the tutor is replying is refused, not interleaved", async () => {
    const { model } = fauxTutorModel([fauxAssistantMessage("slow reply here")], { tokensPerSecond: 4 });
    const engine = createEngine({ model });

    await engine.execute({ type: "say", conversationId: main, text: "first" });

    expect(await engine.execute({ type: "say", conversationId: main, text: "second" })).toMatchObject({ ok: false, error: { code: "busy" } });
  });

  test("stop when nothing is streaming is a harmless no-op", async () => {
    const engine = createEngine({ model: fauxTutorModel([]).model });

    expect(await engine.execute({ type: "stop", conversationId: main })).toEqual({ ok: true });
  });

  test("commands for an unknown conversation are refused", async () => {
    const engine = createEngine({ model: fauxTutorModel([]).model });

    expect(await engine.execute({ type: "say", conversationId: conversationId("nope"), text: "hi" })).toMatchObject({
      ok: false,
      error: { code: "unknown-conversation" },
    });
  });
});
