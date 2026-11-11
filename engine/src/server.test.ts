import { afterEach, describe, expect, test } from "bun:test";
import { fauxAssistantMessage } from "@earendil-works/pi-ai/providers/faux";
import type { ConversationEvent } from "@flawlezz/protocol";
import { createEngine } from "./engine.ts";
import { startServer, type RunningServer } from "./server.ts";
import { fauxTutorModel } from "./test-support.ts";

const token = "test-token";
const origin = "tauri://localhost";
let server: RunningServer | undefined;

afterEach(() => server?.stop());

function start(responses = [fauxAssistantMessage("Hi from the tutor.")], tokensPerSecond?: number) {
  const { model } = fauxTutorModel(responses, tokensPerSecond ? { tokensPerSecond } : {});
  server = startServer({ engine: createEngine({ model }), token, allowedOrigins: [origin], port: 0 });
  return `http://127.0.0.1:${server.port}`;
}

const auth = { authorization: `Bearer ${token}` };

/** Reads server-sent events from a response until an event of type `until` arrived. */
async function readEventsUntil(response: Response, until: ConversationEvent["type"]): Promise<ConversationEvent[]> {
  const reader = response.body!.pipeThrough(new TextDecoderStream()).getReader();
  const events: ConversationEvent[] = [];
  let buffer = "";
  while (!events.some((event) => event.type === until)) {
    const { value, done } = await reader.read();
    if (done) break;
    buffer += value;
    let end: number;
    while ((end = buffer.indexOf("\n\n")) >= 0) {
      const data = buffer.slice(0, end).split("\n").filter((l) => l.startsWith("data: ")).map((l) => l.slice(6)).join("\n");
      buffer = buffer.slice(end + 2);
      if (data) events.push(JSON.parse(data));
    }
  }
  await reader.cancel();
  return events;
}

describe("server", () => {
  test("refuses requests without the token", async () => {
    const base = start();

    expect((await fetch(`${base}/conversations/main/events`)).status).toBe(401);
    expect((await fetch(`${base}/commands`, { method: "POST", body: "{}" })).status).toBe(401);
    expect((await fetch(`${base}/conversations/main/events`, { headers: { authorization: "Bearer wrong" } })).status).toBe(401);
  });

  test("streams a snapshot first, then the reply to a command", async () => {
    const base = start();
    const stream = await fetch(`${base}/conversations/main/events`, { headers: auth });
    expect(stream.headers.get("content-type")).toStartWith("text/event-stream");

    const command = await fetch(`${base}/commands`, { method: "POST", headers: auth, body: JSON.stringify({ type: "say", conversationId: "main", text: "hi" }) });
    expect(command.status).toBe(200);

    const types = (await readEventsUntil(stream, "message-completed")).map((e) => e.type);
    expect(types.slice(0, 3)).toEqual(["snapshot", "message-added", "message-added"]);
    expect(types).toContain("text-appended");
    expect(types.at(-1)).toBe("message-completed");
  });

  test("rejects a malformed command with a reason", async () => {
    const base = start();
    const response = await fetch(`${base}/commands`, { method: "POST", headers: auth, body: JSON.stringify({ type: "say", conversationId: "main" }) });

    expect(response.status).toBe(400);
    expect(await response.json()).toMatchObject({ error: { code: "invalid-command" } });
  });

  test("rejects invalid JSON with a reason", async () => {
    const base = start();
    const response = await fetch(`${base}/commands`, { method: "POST", headers: auth, body: "{nope" });

    expect(response.status).toBe(400);
  });

  test("answers 404 for an unknown conversation stream", async () => {
    const base = start();

    expect((await fetch(`${base}/conversations/nope/events`, { headers: auth })).status).toBe(404);
  });

  test("answers 409 when the tutor is busy", async () => {
    const base = start([fauxAssistantMessage("a slow and long reply")], 2);
    const body = JSON.stringify({ type: "say", conversationId: "main", text: "hi" });

    await fetch(`${base}/commands`, { method: "POST", headers: auth, body });
    const second = await fetch(`${base}/commands`, { method: "POST", headers: auth, body });

    expect(second.status).toBe(409);
  });

  test("allows the app's own origin and nobody else's", async () => {
    const base = start();
    const preflight = (from: string) =>
      fetch(`${base}/commands`, { method: "OPTIONS", headers: { origin: from, "access-control-request-method": "POST", "access-control-request-headers": "authorization, content-type" } });

    const allowed = await preflight(origin);
    expect(allowed.status).toBe(204);
    expect(allowed.headers.get("access-control-allow-origin")).toBe(origin);
    expect(allowed.headers.get("access-control-allow-headers")).toContain("authorization");

    const other = await preflight("https://evil.example");
    expect(other.headers.get("access-control-allow-origin")).toBeNull();
  });
});
