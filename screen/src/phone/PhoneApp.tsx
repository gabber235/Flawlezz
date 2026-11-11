import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { engineClient, type EngineClient } from "../engine/client.ts";
import { linkProblem, type LinkState, type PhoneLink } from "./link.ts";
import { forgetSeen, remembered, remembering } from "./remember.ts";
import "./phone.css";

/**
 * The phone: pairs with a Mac once, then shows the same app as the Mac, reaching its engine
 * over the link. While the Mac is out of reach the last screen stays, under a line saying so.
 */
export function PhoneApp({ link, home }: { link: PhoneLink; home: (client: EngineClient) => ReactNode }) {
  const [state, setState] = useState<LinkState>();
  useEffect(() => {
    let current = true;
    const stop = link.listen(setState);
    void link.state().then((first) => current && setState((seen) => seen ?? first));
    // Coming back to the app is the moment to try an away Mac again.
    const visible = () => document.visibilityState === "visible" && void link.retry();
    document.addEventListener("visibilitychange", visible);
    return () => {
      current = false;
      stop();
      document.removeEventListener("visibilitychange", visible);
    };
  }, [link]);

  // The engine's address changes when the Mac restarts; a new client follows it, and the last
  // one stays on screen while the Mac is away.
  const url = state?.state === "connected" ? state.url : undefined;
  const token = state?.state === "connected" ? state.token : undefined;
  const fresh = useMemo(() => (url && token ? remembering(engineClient({ url, token }, "phone"), localStorage) : undefined), [url, token]);
  const lastClient = useRef<EngineClient>(undefined);
  if (fresh) lastClient.current = fresh;
  // Started while the Mac is away: what the phone saw last time, read only.
  const paired = state !== undefined && state.state !== "unpaired";
  const offline = useMemo(() => (paired ? remembered(localStorage) : undefined), [paired]);
  // An unpaired phone keeps nothing from the Mac.
  useEffect(() => {
    if (state?.state === "unpaired") forgetSeen(localStorage);
  }, [state?.state]);
  const client = fresh ?? lastClient.current ?? offline;

  if (!state) return <div className="startup" />;
  if (!client || state.state === "unpaired" || state.state === "pairing" || (state.state === "refused" && !state.mac)) return <PairPage link={link} state={state} />;
  return (
    <div className="phone-shell">
      <LinkBanner state={state} onRetry={() => void link.retry()} onPairAgain={() => void link.forget()} />
      {home(client)}
    </div>
  );
}

/** Says what is wrong with the link, only when something is; quiet otherwise. */
function LinkBanner({ state, onRetry, onPairAgain }: { state: LinkState; onRetry: () => void; onPairAgain: () => void }) {
  const [slowHidden, setSlowHidden] = useState(false);
  // A short reconnect is normal; only one that lasts gets a line.
  const [lasting, setLasting] = useState(false);
  useEffect(() => {
    setLasting(false);
    if (state.state !== "connecting") return;
    const wait = setTimeout(() => setLasting(true), 1500);
    return () => clearTimeout(wait);
  }, [state.state]);

  switch (state.state) {
    case "away":
      return (
        <p className="link-banner" role="status">
          <span>
            <strong>{state.mac || "Your Mac"}</strong> is asleep or off. The tutor is back when it is.
          </span>
          <button className="text-button" type="button" onClick={onRetry}>
            Try now
          </button>
        </p>
      );
    case "connecting":
      return lasting ? (
        <p className="link-banner" role="status">
          Reaching {state.mac || "your Mac"}...
        </p>
      ) : null;
    case "refused":
      return (
        <p className="link-banner" role="alert">
          <span>{state.reason}</span>
          <button className="text-button" type="button" onClick={onPairAgain}>
            Pair again
          </button>
        </p>
      );
    case "connected":
      return state.slow && !slowHidden ? (
        <p className="link-banner" data-kind="slow" role="status">
          <span>Slow connection: it goes through a relay. A private network such as Tailscale on both makes it quick.</span>
          <button className="text-button" type="button" onClick={() => setSlowHidden(true)}>
            OK
          </button>
        </p>
      ) : null;
    default:
      return null;
  }
}

/** Pairing with the Mac: scan its code, or paste it. */
function PairPage({ link, state }: { link: PhoneLink; state: LinkState }) {
  const [code, setCode] = useState("");
  const [problem, setProblem] = useState<string>();
  const pairing = state.state === "pairing";
  const refused = state.state === "refused" ? state.reason : undefined;

  async function pair(text: string) {
    setProblem(undefined);
    const ended = await link.pair(text.trim()).catch((error: unknown) => {
      setProblem(linkProblem(error));
      return undefined;
    });
    if (ended?.state === "refused") setProblem(ended.reason);
  }

  async function scan() {
    setProblem(undefined);
    const scanned = await link.scan!().catch((error: unknown) => {
      setProblem(linkProblem(error));
      return undefined;
    });
    if (scanned) await pair(scanned);
  }

  const shown = problem ?? refused;
  return (
    <main className="pair-page">
      <p className="pair-mark">Flawlezz</p>
      <h1 className="pair-title">Pair with your Mac</h1>
      <ol className="pair-steps">
        <li>
          On your Mac, open <strong>Flawlezz</strong>.
        </li>
        <li>
          In the menu, under <strong>Phone</strong>, choose <strong>Pair a phone</strong>.
        </li>
        <li>Scan the code it shows. This phone then reaches your Mac at home and away.</li>
      </ol>
      {shown && !pairing && <p className="pair-problem">{shown}</p>}
      {pairing ? (
        <p className="pair-waiting" role="status">
          <span className="typing" aria-hidden>
            <i />
            <i />
            <i />
          </span>
          Pairing with your Mac...
        </p>
      ) : (
        <div className="pair-actions">
          {link.scan && (
            <button className="press-button" type="button" onClick={() => void scan()}>
              Scan the code
            </button>
          )}
          <details className="pair-paste" open={!link.scan || undefined}>
            <summary>{link.scan ? "Paste the code instead" : "Paste the code from your Mac"}</summary>
            <textarea value={code} onChange={(event) => setCode(event.target.value)} placeholder="flawlezz://pair?..." aria-label="Pairing code" autoCapitalize="off" autoCorrect="off" spellCheck={false} />
            <button className="press-button press-quiet" type="button" disabled={!code.trim()} onClick={() => void pair(code)}>
              Pair
            </button>
          </details>
        </div>
      )}
    </main>
  );
}
