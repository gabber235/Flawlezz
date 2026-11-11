import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage, fauxText, fauxToolCall } from "@earendil-works/pi-ai/providers/faux";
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

  test("material added in the chat shows there with a reading card, and the tutor talks while it reads", async () => {
    const { engine, contexts } = await testEngine({ responses: [fauxAssistantMessage("What is it for?")], reads: [["Unit tests"]] });
    const replied = nextEvent(engine, main, "message-completed");
    const file = { name: "notes.md", mediaType: "text/markdown", bytes: new TextEncoder().encode("# Unit tests\nThey test one unit.") };

    const result = await engine.addMaterial(main, file);
    expect(result).toEqual({ ok: true, material: expect.any(String) });
    const material = (result as { material: string }).material;
    await replied;

    expect(engine.conversation(main)?.messages.slice(1).map((m) => [m.role, m.parts]) as unknown).toEqual([
      ["learner", [{ kind: "material", material, name: "notes.md" }]],
      ["tutor", [{ kind: "reading", material }]],
      ["tutor", [{ kind: "text", text: "What is it for?" }]],
    ]);
    expect(contexts[0]!.messages.at(-1)).toEqual({ role: "user", text: '(I added "notes.md", 1 part. The app reads it in the background and shows the reading.)' });
    expect(contexts[0]!.systemPrompt).toContain('- "notes.md", 1 part:');
    await new Promise<void>((resolve) => {
      const stop = engine.subscribeLibrary((library) => {
        if (library.units.length === 0) return;
        queueMicrotask(() => stop());
        resolve();
      });
    });
    expect(engine.library.units.map((u) => u.title)).toEqual(["Unit tests"]);
  });

  test("files it cannot read are refused with words for the learner, and nothing is added", async () => {
    const { engine } = await testEngine();
    const result = await engine.addMaterial(main, { name: "song.mp3", mediaType: "audio/mpeg", bytes: new Uint8Array([1]) });
    expect(result).toMatchObject({ ok: false, error: { code: "unreadable-material", message: expect.stringContaining("PDFs, text and Markdown notes, and pictures work.") } });
    expect(engine.conversation(main)?.messages).toHaveLength(1);
    expect(engine.library.materials).toEqual([]);
  });

  test("the tutor can call tools mid reply; their results go back and the reply carries on", async () => {
    const { engine, contexts } = await testEngine({
      responses: [
        fauxAssistantMessage([fauxText("Thanks."), fauxToolCall("note_knowledge", { idea: "Standard error", state: "knows", evidence: "Knew SE halves.", topic: "Estimation" })], { stopReason: "toolUse" }),
        fauxAssistantMessage("Next question."),
      ],
    });
    const completed = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "It halves." });
    await completed;

    expect(engine.conversation(main)?.messages.at(-1)?.parts).toEqual([{ kind: "text", text: "Thanks.\n\nNext question." }]);
    const [unit] = engine.library.units;
    expect(unit).toMatchObject({ title: "Standard error", topic: "Estimation", from: [] });
    expect(engine.library.knowledge[unit!.id]).toMatchObject({ state: "knows", evidence: "Knew SE halves." });
    expect(contexts[1]!.systemPrompt).toContain("- Standard error: Knew SE halves. (not sourced) [knows: Knew SE halves.]");
  });

  test("answers to ask blocks are locked: once, only for asked questions, and the tutor hears them", async () => {
    const ask = ":::ask[1 of 2]{#q1 answer=number}\nBy what factor does the SE shrink when n quadruples?\n:::";
    const { engine, contexts } = await testEngine({ responses: [fauxAssistantMessage(ask), fauxAssistantMessage("Noted.")] });
    let completed = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "Quiz me." });
    await completed;

    expect(await engine.execute({ type: "answer", conversationId: main, ask: "q9", text: "2" })).toMatchObject({ ok: false, error: { code: "unknown-ask" } });
    expect(await engine.execute({ type: "answer", conversationId: main, ask: "q1", text: "  " })).toMatchObject({ ok: false, error: { code: "invalid-command" } });
    completed = nextEvent(engine, main, "message-completed");
    expect(await engine.execute({ type: "answer", conversationId: main, ask: "q1", text: " 2 " })).toEqual({ ok: true });
    await completed;
    expect(await engine.execute({ type: "answer", conversationId: main, ask: "q1", text: "4" })).toMatchObject({ ok: false, error: { code: "already-answered" } });

    expect(engine.conversation(main)?.messages.at(-2)?.parts).toEqual([{ kind: "answer", ask: "q1", text: "2" }]);
    expect(contexts[1]!.messages.at(-1)).toEqual({ role: "user", text: "(My locked answer to q1: 2)" });
  });

  test("I don't know is always an answer", async () => {
    const { engine, contexts } = await testEngine({ responses: [fauxAssistantMessage(":::ask{#why}\nWhy?\n:::"), fauxAssistantMessage("Fine.")] });
    let completed = nextEvent(engine, main, "message-completed");
    await engine.execute({ type: "say", conversationId: main, text: "Go." });
    await completed;
    completed = nextEvent(engine, main, "message-completed");
    expect(await engine.execute({ type: "answer", conversationId: main, ask: "why", text: "", dontKnow: true })).toEqual({ ok: true });
    await completed;
    expect(engine.conversation(main)?.messages.at(-2)?.parts).toEqual([{ kind: "answer", ask: "why", text: "", dontKnow: true }]);
    expect(contexts[1]!.messages.at(-1)).toEqual({ role: "user", text: "(My locked answer to why: I don't know.)" });
  });
});
