import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage, fauxText, fauxThinking } from "@earendil-works/pi-ai";
import { LessonBusy, LessonHub, type LessonEvent } from "./lesson.ts";
import { scriptedModel, demoDataDir, until } from "./test-support.ts";

async function setup(options?: Parameters<typeof scriptedModel>[0]) {
  const data = await demoDataDir();
  const { faux, model } = scriptedModel(options);
  const hub = new LessonHub({ dataDir: data, model, rules: "rules" });
  return { data, faux, model, hub };
}
function watch(session: { subscribe(l: (e: LessonEvent) => void): () => void }) {
  const events: LessonEvent[] = [];
  session.subscribe((e) => events.push(e));
  return events;
}
const idle = (s: { view(): { state: { kind: string } } }) => s.view().state.kind !== "working";

describe("lesson", () => {
  test("a new lesson opens with the tutor speaking; the opening cue stays hidden", async () => {
    const { faux, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxText("Welcome. Here is a question.")])]);
    const session = await hub.create("demo");
    await until(() => idle(session));
    expect(session.view().messages).toEqual([{ role: "tutor", text: "Welcome. Here is a question." }]);
  });

  test("subscribers get a snapshot, then live text", async () => {
    const { faux, hub } = await setup({ tokensPerSecond: 200 });
    faux.setResponses([fauxAssistantMessage([fauxText("Hello learner")])]);
    const session = await hub.create("demo");
    const events = watch(session);
    await until(() => idle(session));
    expect(events[0]?.type).toBe("snapshot");
    expect(events.some((e) => e.type === "text")).toBe(true);
    expect(events.at(-1)?.type).toBe("idle");
  });

  test("a lesson resumes from disk with everything said so far", async () => {
    const { data, faux, model, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxText("First")]), fauxAssistantMessage([fauxText("Second")])]);
    const session = await hub.create("demo");
    await until(() => idle(session));
    session.send("my answer");
    await until(() => idle(session));
    const reopened = await new LessonHub({ dataDir: data, model, rules: "rules" }).open("demo", session.id);
    expect(reopened.view().messages.map((m) => m.text)).toEqual(["First", "my answer", "Second"]);
  });

  test("thinking stays on the hub", async () => {
    const { faux, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxThinking("secret answer"), fauxText("Question?")])]);
    const session = await hub.create("demo");
    const events = watch(session);
    await until(() => idle(session));
    expect(JSON.stringify([events, session.view()])).not.toContain("secret answer");
  });

  test("only one turn runs at a time", async () => {
    const { faux, hub } = await setup({ tokensPerSecond: 50 });
    faux.setResponses([fauxAssistantMessage([fauxText("a fairly long reply to wait for")])]);
    const session = await hub.create("demo");
    expect(() => session.send("too early")).toThrow(LessonBusy);
    session.stop();
    await until(() => idle(session));
  });

  test("after a failure, trying again reruns the turn without repeating the message", async () => {
    const { faux, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxText("Opening")])]);
    const session = await hub.create("demo");
    await until(() => idle(session));
    faux.setResponses([]);
    session.send("answer");
    await until(() => idle(session));
    expect(session.view().state.kind).toBe("failed");
    faux.setResponses([fauxAssistantMessage([fauxText("Recovered")])]);
    session.retry();
    await until(() => idle(session));
    expect(session.view().messages.map((m) => m.text)).toEqual(["Opening", "answer", "Recovered"]);
    expect(session.view().state.kind).toBe("ready");
  });

  test("trying again needs something to answer", async () => {
    const { faux, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxText("Opening")])]);
    const session = await hub.create("demo");
    await until(() => idle(session));
    expect(() => session.retry()).toThrow("nothing to retry");
  });

  test("lessons are listed oldest first and numbered", async () => {
    const { faux, hub } = await setup();
    faux.setResponses([fauxAssistantMessage([fauxText("One")]), fauxAssistantMessage([fauxText("Two")])]);
    const a = await hub.create("demo");
    await until(() => idle(a));
    const b = await hub.create("demo");
    await until(() => idle(b));
    expect((await hub.list("demo")).map((l) => [l.id, l.number])).toEqual([[a.id, 1], [b.id, 2]]);
  });
});
