import { timingSafeEqual } from "node:crypto";
import { conversationId, parseCommand, type CommandErrorCode } from "@flawlezz/protocol";
import type { Engine } from "./engine.ts";

export interface ServerOptions {
  readonly engine: Engine;
  /** Shared secret every request must carry as `Authorization: Bearer <token>`. */
  readonly token: string;
  /** Origins allowed to call from a browser context, for example `tauri://localhost`. */
  readonly allowedOrigins: readonly string[];
  /** 0 picks a free port. */
  readonly port: number;
}

export interface RunningServer {
  readonly port: number;
  stop(): void;
}

const keepaliveMs = 15_000;
const statusFor: Record<CommandErrorCode, number> = {
  "invalid-command": 400,
  "unknown-conversation": 404,
  busy: 409,
  "not-connected": 409,
  "nothing-to-answer": 409,
  "unknown-provider": 404,
  "unknown-model": 404,
  "unknown-material": 404,
  "unreadable-material": 422,
};

/**
 * Serves the engine on 127.0.0.1 only. Screens read a conversation (`GET /conversations/:id/events`)
 * and the setup (`GET /setup/events`) as server-sent events, and send commands (`POST /commands`). Every request needs
 * the token, because any local process could otherwise reach the engine.
 */
export function startServer({ engine, token, allowedOrigins, port }: ServerOptions): RunningServer {
  const expected = Buffer.from(token);
  const matches = (given: string) => {
    const bytes = Buffer.from(given);
    return bytes.length === expected.length && timingSafeEqual(bytes, expected);
  };
  // Event streams may carry the token in the address instead: EventSource cannot send headers.
  // Commands change state, so they need the header.
  const authorized = (request: Request) => {
    const header = request.headers.get("authorization");
    if (header?.startsWith("Bearer ")) return matches(header.slice(7));
    const fromAddress = new URL(request.url).searchParams.get("token");
    return request.method === "GET" && fromAddress !== null && matches(fromAddress);
  };

  const corsHeaders = (request: Request): Record<string, string> => {
    const origin = request.headers.get("origin");
    if (!origin || !allowedOrigins.includes(origin)) return {};
    return {
      "access-control-allow-origin": origin,
      "access-control-allow-methods": "GET, POST",
      "access-control-allow-headers": "authorization, content-type",
      "access-control-max-age": "600",
      vary: "origin",
    };
  };

  const json = (request: Request, status: number, body: unknown) =>
    new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", ...corsHeaders(request) } });

  const server = Bun.serve({
    hostname: "127.0.0.1",
    port,
    // Event streams stay open for a whole session; keepalives keep them under this limit.
    idleTimeout: 60,
    async fetch(request) {
      if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(request) });
      if (!authorized(request)) return json(request, 401, { error: { code: "unauthorized", message: "missing or wrong token" } });

      const url = new URL(request.url);
      const events = url.pathname.match(/^\/conversations\/([^/]+)\/events$/);
      if (request.method === "GET" && events) return streamConversation(request, decodeURIComponent(events[1]!));
      if (request.method === "GET" && url.pathname === "/setup/events") return stream(request, (send) => engine.subscribeSetup((setup) => send({ type: "setup", setup })));
      if (request.method === "POST" && url.pathname === "/commands") return runCommand(request);
      return json(request, 404, { error: { code: "not-found", message: `${request.method} ${url.pathname}` } });
    },
  });

  function streamConversation(request: Request, id: string): Response {
    // Checked before the stream exists: its start() subscribes and arms the keepalive right away.
    if (!engine.conversation(conversationId(id))) return json(request, 404, { error: { code: "unknown-conversation", message: `no conversation "${id}"` } });
    return stream(request, (send) => engine.subscribe(conversationId(id), send)!);
  }

  /** An event stream fed by `subscribe`, which returns its unsubscribe function. */
  function stream(request: Request, subscribe: (send: (event: unknown) => void) => () => void): Response {
    const encoder = new TextEncoder();
    let cleanup = () => {};
    const body = new ReadableStream<Uint8Array>({
      start(controller) {
        const write = (text: string) => controller.enqueue(encoder.encode(text));
        const unsubscribe = subscribe((event) => write(`data: ${JSON.stringify(event)}\n\n`));
        const keepalive = setInterval(() => write(": keepalive\n\n"), keepaliveMs);
        cleanup = () => {
          clearInterval(keepalive);
          unsubscribe();
        };
        request.signal.addEventListener("abort", () => cleanup());
      },
      cancel: () => cleanup(),
    });
    return new Response(body, { headers: { "content-type": "text/event-stream", "cache-control": "no-store", ...corsHeaders(request) } });
  }

  async function runCommand(request: Request): Promise<Response> {
    let input: unknown;
    try {
      input = await request.json();
    } catch {
      return json(request, 400, { error: { code: "invalid-command", message: "body is not JSON" } });
    }
    const parsed = parseCommand(input);
    if (!parsed.ok) return json(request, 400, { error: parsed.error });
    const result = await engine.execute(parsed.command);
    return result.ok ? json(request, 200, result) : json(request, statusFor[result.error.code], { error: result.error });
  }

  return { port: server.port!, stop: () => server.stop(true) };
}
