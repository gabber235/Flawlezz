import { describe, expect, test } from "bun:test";
import { fauxAssistantMessage, fauxText, fauxThinking } from "@earendil-works/pi-ai";
import { LessonHub } from "./lesson.ts";
import { handleApi } from "./server.ts";
import { demoDataDir, scriptedModel } from "./test-support.ts";

async function api() {
  const dataDir = await demoDataDir();
  const { faux, model } = scriptedModel();
  const hub = new LessonHub({ dataDir, model, rules: "rules" });
  const call = (path: string, init?: RequestInit) => handleApi(new Request(`http://hub${path}`, init), { dataDir, hub });
  const post = (path: string, body?: unknown) => call(path, { method: "POST", body: body === undefined ? undefined : JSON.stringify(body) });
  return { faux, call, post };
}

/** Reads server-sent events until the lesson goes idle or fails. */
async function readEvents(res: Response) {
  const reader = res.body!.pipeThrough(new TextDecoderStream()).getReader();
  let raw = "";
  while (!/"type":"(idle|failed)"|"state":{"kind":"(ready|failed)"/.test(raw)) {
    const { value, done } = await reader.read();
    if (done) break;
    raw += value;
  }
  await reader.cancel();
  return raw;
}

describe("api", () => {
  test("lists goals", async () => {
    const { call } = await api();
    expect(await (await call("/api/goals")).json()).toEqual([{ id: "demo", title: "Demo goal" }]);
  });

  test("a lesson can be created, watched live and answered", async () => {
    const { faux, call, post } = await api();
    faux.setResponses([fauxAssistantMessage([fauxText("Opening question")]), fauxAssistantMessage([fauxText("Follow up")])]);
    const created = await post("/api/goals/demo/lessons");
    expect(created.status).toBe(201);
    const { id } = (await created.json()) as { id: string };
    const events = await call(`/api/goals/demo/lessons/${id}/events`);
    expect(events.headers.get("content-type")).toContain("text/event-stream");
    expect(await readEvents(events)).toContain("Opening question");
    expect((await post(`/api/goals/demo/lessons/${id}/turn`, { text: "my reasoning" })).status).toBe(202);
    expect(await readEvents(await call(`/api/goals/demo/lessons/${id}/events`))).toContain("Follow up");
  });

  test("the wire never carries thinking", async () => {
    const { faux, call, post } = await api();
    faux.setResponses([fauxAssistantMessage([fauxThinking("hidden reasoning"), fauxText("Asked")])]);
    const { id } = (await (await post("/api/goals/demo/lessons")).json()) as { id: string };
    expect(await readEvents(await call(`/api/goals/demo/lessons/${id}/events`))).not.toContain("hidden reasoning");
  });

  test("bad requests get clear statuses", async () => {
    const { faux, call, post } = await api();
    faux.setResponses([fauxAssistantMessage([fauxText("Opening")])]);
    expect((await post("/api/goals/missing/lessons")).status).toBe(404);
    expect((await call("/api/goals/demo/lessons/nope/events")).status).toBe(404);
    expect((await call("/api/goals/demo/lessons/..%2F..%2Fgoal/events")).status).toBe(404);
    const { id } = (await (await post("/api/goals/demo/lessons")).json()) as { id: string };
    await readEvents(await call(`/api/goals/demo/lessons/${id}/events`));
    expect((await post(`/api/goals/demo/lessons/${id}/turn`, { text: "   " })).status).toBe(400);
    expect((await post(`/api/goals/demo/lessons/${id}/retry`)).status).toBe(409);
  });
});
