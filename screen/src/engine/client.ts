import { invoke, isTauri } from "@tauri-apps/api/core";
import type { Command, CommandErrorCode, ConversationEvent, ConversationId } from "@flawlezz/protocol";
import { eventStreamParser } from "./event-stream.ts";

/** Where the engine listens, and the token it requires. */
export interface EngineAddress {
  readonly url: string;
  readonly token: string;
}

export type Connection = "connecting" | "connected" | "reconnecting";

/** Why a command did not run: the engine refused it, or could not be reached at all. */
export interface SendFailure {
  readonly code: CommandErrorCode | "unreachable";
  readonly message: string;
}

export interface EngineClient {
  /**
   * Follows a conversation: every event goes to `onEvent`, starting with a snapshot.
   * Reconnects by itself after a drop; the fresh snapshot replaces stale state.
   * Returns the function that stops following.
   */
  watch(id: ConversationId, onEvent: (event: ConversationEvent) => void, onConnection: (connection: Connection) => void): () => void;
  send(command: Command): Promise<{ ok: true } | { ok: false; error: SendFailure }>;
}

/**
 * Finds the engine. Inside the app the shell knows it; in a plain browser (development,
 * tests) it comes from `?engine=<url>&token=<token>`.
 */
export async function engineAddress(): Promise<EngineAddress> {
  if (isTauri()) return invoke<EngineAddress>("engine_address");
  const params = new URLSearchParams(location.search);
  const url = params.get("engine");
  const token = params.get("token");
  if (!url || !token) throw new Error("Open this page from the app, or add ?engine=<url>&token=<token> to the address.");
  return { url, token };
}

const retryDelays = [250, 500, 1000, 2000, 5000];

export function engineClient({ url, token }: EngineAddress): EngineClient {
  const headers = { authorization: `Bearer ${token}` };

  return {
    watch(id, onEvent, onConnection) {
      const abort = new AbortController();
      void (async () => {
        for (let attempt = 0; !abort.signal.aborted; attempt++) {
          onConnection(attempt === 0 ? "connecting" : "reconnecting");
          try {
            const response = await fetch(`${url}/conversations/${encodeURIComponent(id)}/events`, { headers, signal: abort.signal });
            if (!response.ok || !response.body) throw new Error(`engine answered ${response.status}`);
            const parser = eventStreamParser((data) => {
              attempt = 0;
              onEvent(JSON.parse(data) as ConversationEvent);
            });
            onConnection("connected");
            const reader = response.body.pipeThrough(new TextDecoderStream()).getReader();
            for (let chunk = await reader.read(); !chunk.done; chunk = await reader.read()) parser.push(chunk.value);
          } catch {
            // Falls through to the retry below; an abort ends the loop instead.
          }
          if (!abort.signal.aborted) await sleep(retryDelays[Math.min(attempt, retryDelays.length - 1)]!);
        }
      })();
      return () => abort.abort();
    },

    async send(command) {
      try {
        const response = await fetch(`${url}/commands`, { method: "POST", headers: { ...headers, "content-type": "application/json" }, body: JSON.stringify(command) });
        if (response.ok) return { ok: true };
        const body = (await response.json().catch(() => undefined)) as { error?: SendFailure } | undefined;
        return { ok: false, error: body?.error ?? { code: "unreachable", message: `engine answered ${response.status}` } };
      } catch (error) {
        return { ok: false, error: { code: "unreachable", message: error instanceof Error ? error.message : String(error) } };
      }
    },
  };
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
