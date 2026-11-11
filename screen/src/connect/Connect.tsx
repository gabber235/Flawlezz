import { useEffect, useRef, useState, type FormEvent } from "react";
import type { AiConnection, Command } from "@flawlezz/protocol";
import { TypingDots } from "../controls.tsx";
import type { EngineClient } from "../engine/client.ts";
import { openInBrowser } from "../platform.ts";
import { connectStage } from "./connect-stage.ts";
import "./connect.css";

interface ConnectProps {
  readonly client: EngineClient;
  readonly ai: Extract<AiConnection, { status: "unconnected" }>;
}

const keysPage = "https://openrouter.ai/settings/keys";

/** The first thing a new learner sees: connect the AI model the tutor runs on. */
export function Connect({ client, ai }: ConnectProps) {
  const view = connectStage(ai);
  const [failure, setFailure] = useState<string>();
  const startedHere = useRef(false);
  const openedUrl = useRef<string>(undefined);

  async function send(command: Command): Promise<boolean> {
    const result = await client.send(command);
    setFailure(result.ok ? undefined : result.error.code === "unreachable" ? "Couldn't reach the engine. Try again." : result.error.message);
    return result.ok;
  }

  function signIn(method: "browser" | "key") {
    startedHere.current = method === "browser";
    void send({ type: "sign-in", provider: "openrouter", method });
  }

  // Opens the provider's page once, on the screen that asked for it.
  const url = view.stage === "browser" ? view.url : undefined;
  useEffect(() => {
    if (!url || !startedHere.current || openedUrl.current === url) return;
    openedUrl.current = url;
    void openInBrowser(url);
  }, [url]);

  const cancel = () => void send({ type: "cancel-sign-in" });

  return (
    <div className="connect" data-tauri-drag-region>
      <main className="connect-card">
        <h1 className="connect-title">Let's get you a tutor</h1>
        <p className="connect-lead">Flawlezz runs on an AI model you connect. It takes a minute, and nothing runs on our servers.</p>

        <section className="connect-step" aria-labelledby="connect-ai">
          <h2 id="connect-ai" className="connect-step-name">
            The AI model
          </h2>

          {view.stage === "choose" && (
            <div className="connect-body">
              {view.problem && (
                <p className="connect-problem" role="alert">
                  {view.problem}
                </p>
              )}
              <button className="press-button connect-main" onClick={() => signIn("browser")}>
                Connect with OpenRouter
              </button>
              <p className="connect-hint">Opens OpenRouter in your browser. Sign in or make an account there, then come back here.</p>
              <button className="text-button" onClick={() => signIn("key")}>
                I already have a key
              </button>
            </div>
          )}

          {view.stage === "starting" && (
            <div className="connect-body connect-waiting">
              <TypingDots label="Starting" />
            </div>
          )}

          {view.stage === "browser" && <BrowserStep url={view.url} canPaste={view.canPaste ?? false} send={send} onCancel={cancel} />}

          {view.stage === "key" && <KeyStep send={send} onCancel={cancel} />}

          {view.stage === "checking" && (
            <div className="connect-body connect-waiting">
              <TypingDots label="Checking" />
              <p className="connect-hint">Checking that it works…</p>
            </div>
          )}

          {failure && (
            <p className="connect-problem" role="alert">
              {failure}
            </p>
          )}
        </section>

        <p className="connect-privacy">What you share with your tutor, like messages and files, goes to the AI provider you connect.</p>
      </main>
    </div>
  );
}

interface StepProps {
  readonly send: (command: Command) => Promise<boolean>;
  readonly onCancel: () => void;
}

function BrowserStep({ url, canPaste, send, onCancel }: StepProps & { url?: string; canPaste: boolean }) {
  const [code, setCode] = useState("");

  async function paste(event: FormEvent) {
    event.preventDefault();
    if (code.trim() && (await send({ type: "answer-sign-in", text: code.trim() }))) setCode("");
  }

  return (
    <div className="connect-body connect-waiting">
      <TypingDots label="Waiting for the browser" />
      <p className="connect-status">Finish signing in on OpenRouter</p>
      <p className="connect-hint">Your browser should have opened. When you approve there, this page moves on by itself.</p>
      <div className="connect-actions">
        {url && (
          <button className="text-button" onClick={() => void openInBrowser(url)}>
            Open the page again
          </button>
        )}
        <button className="text-button connect-cancel" onClick={onCancel}>
          Cancel
        </button>
      </div>
      {canPaste && (
        <details className="connect-fallback">
          <summary>Browser on another device?</summary>
          <form className="connect-row" onSubmit={paste}>
            <input
              className="field"
              value={code}
              onChange={(event) => setCode(event.target.value)}
              placeholder="Paste the address you landed on"
              aria-label="The address you landed on after approving"
            />
            <button className="press-button press-quiet" type="submit" disabled={!code.trim()}>
              Use it
            </button>
          </form>
        </details>
      )}
    </div>
  );
}

function KeyStep({ send, onCancel }: StepProps) {
  const [key, setKey] = useState("");
  const [sending, setSending] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    if (!key.trim() || sending) return;
    setSending(true);
    await send({ type: "answer-sign-in", text: key.trim() });
    setSending(false);
  }

  return (
    <form className="connect-body" onSubmit={submit}>
      <label className="connect-label" htmlFor="connect-key">
        Your OpenRouter key
      </label>
      <div className="connect-row">
        <input
          id="connect-key"
          className="field"
          type="password"
          value={key}
          onChange={(event) => setKey(event.target.value)}
          placeholder="sk-or-…"
          autoComplete="off"
          spellCheck={false}
          autoFocus
        />
        <button className="press-button" type="submit" disabled={!key.trim() || sending}>
          Connect
        </button>
      </div>
      <p className="connect-hint">
        It stays in your Mac's keychain.{" "}
        <button type="button" className="text-button" onClick={() => void openInBrowser(keysPage)}>
          Make a key
        </button>
      </p>
      <button type="button" className="text-button connect-cancel" onClick={onCancel}>
        Back
      </button>
    </form>
  );
}
