import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage } from "@earendil-works/pi-ai/providers/faux";
import { conversationId, type ConversationEvent } from "@flawlezz/protocol";
import { createEngine } from "./engine.ts";
import { tutorSystemPrompt, welcomeText } from "./tutor-voice.ts";
import { nextEvent, setupWhere, testAi, testEngine, testLibrary } from "./test-support.ts";

const main = conversationId("main");

describe("engine", () => {
  test("a say command adds the learner message and streams the tutor reply", async () => {
    const { engine } = await testEngine({ responses: [fauxAssistantMessage("Hello there!")], fauxOptions: { tokenSize: { min: 1, max: 2 } } });
    const events: ConversationEvent[] = [];
    engine.subscribe(main, (event) => events.push(event));

    const completed = nextEvent(engine, main, "message-completed");
    expect(await engine.execute({ type: "say", conversationId: main, text: "hi" })).toEqual({ ok: true });
    await completed;

    expect(engine.conversation(main)?.messages.map((m) => [m.role, m.status, m.parts])).toEqual([
      ["tutor", "complete", [{ kind: "text", text: welcomeText }]],
      ["learner", "complete", [{ kind: "text", text: "hi" }]],
      ["tutor", "complete", [{ kind: "text", text: "Hello there!" }]],
    ]);
    expect(events.filter((e) => e.type === "text-appended").length).toBeGreaterThan(1);
  });

  test("the model sees earlier finished messages as context", async () => {
    const { engine, contexts } = await testEngine({ responses: [fauxAssistantMessage("First."), fauxAssistantMessage("Second.")] });

    const first = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "one" });
    await first;
    const second = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "two" });
    await second;

    expect(contexts[1]).toEqual({
      systemPrompt: tutorSystemPrompt,
      messages: [
        { role: "assistant", text: welcomeText },
        { role: "user", text: "one" },
      { role: "assistant", text: "First." },
        { role: "user", text: "two" },
      ],
    });
  });

  test("a failed reply is dropped with the reason, and the learner message stays", async () => {
    const { engine } = await testEngine({ responses: [fauxAssistantMessage("", { stopReason: "error", errorMessage: "provider exploded" })] });

    const droppedEvent = nextEvent(engine, main, "message-dropped");
    await engine.execute({ type: "say", conversationId: main, text: "hi" });
    const dropped = await droppedEvent;

    expect(dropped).toMatchObject({ reason: "failed", detail: "provider exploded" });
    expect(engine.conversation(main)?.messages.map((m) => m.role)).toEqual(["tutor", "learner"]);
  });

  test("stop drops the reply that is streaming", async () => {
    const { engine } = await testEngine({ responses: [fauxAssistantMessage("a fairly long reply that takes its time to stream")], fauxOptions: { tokensPerSecond: 4 } });

    const streaming = nextEvent(engine, main, "text-appended");
    const dropped = nextEvent(engine, main, "message-dropped");
    await engine.execute({ type: "say", conversationId: main, text: "hi" });
    await streaming;
    expect(await engine.execute({ type: "stop", conversationId: main })).toEqual({ ok: true });

    expect(await dropped).toMatchObject({ reason: "stopped" });
  });

  test("a second say while the tutor is replying is refused, not interleaved", async () => {
    const { engine } = await testEngine({ responses: [fauxAssistantMessage("slow reply here")], fauxOptions: { tokensPerSecond: 4 } });

    await engine.execute({ type: "say", conversationId: main, text: "first" });

    expect(await engine.execute({ type: "say", conversationId: main, text: "second" })).toMatchObject({ ok: false, error: { code: "busy" } });
  });

  test("stop when nothing is streaming is a harmless no-op", async () => {
    const { engine } = await testEngine();

    expect(await engine.execute({ type: "stop", conversationId: main })).toEqual({ ok: true });
  });

  test("commands for an unknown conversation are refused", async () => {
    const { engine } = await testEngine();

    expect(await engine.execute({ type: "say", conversationId: conversationId("nope"), text: "hi" })).toMatchObject({
      ok: false,
      error: { code: "unknown-conversation" },
    });
  });

  test("an unconnected engine refuses to talk and shows no welcome", async () => {
    const { ai } = await testAi();
    const engine = createEngine({ ai, library: await testLibrary(ai) });

    expect(await engine.execute({ type: "say", conversationId: main, text: "hi" })).toMatchObject({ ok: false, error: { code: "not-connected" } });
    expect(engine.conversation(main)?.messages).toEqual([]);
  });

  test("signing in opens the empty conversation with the welcome, once", async () => {
    const { ai } = await testAi();
    const engine = createEngine({ ai, library: await testLibrary(ai) });
    const asked = setupWhere(ai, (setup) => setup.ai.status === "unconnected" && setup.ai.signIn?.ask !== undefined);
    await engine.execute({ type: "sign-in", provider: "openrouter", method: "key" });
    await asked;
    const welcomed = nextEvent(engine, main, "message-added");
    await engine.execute({ type: "answer-sign-in", text: "sk-or-good" });

    expect((await welcomed).message).toMatchObject({ role: "tutor", status: "complete", parts: [{ kind: "text", text: welcomeText }] });
    await engine.execute({ type: "disconnect" });
    expect(engine.conversation(main)?.messages.length).toBe(1);
  });
});
