import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import { createRoot } from "react-dom/client";
import Markdown from "react-markdown";
import remarkGfm from "remark-gfm";
import type { GoalSummary } from "../goal.ts";
import type { LessonEvent, LessonState, LessonSummary, LessonView, ViewMessage } from "../lesson.ts";

const ACTIVITY_WORDS = { thinking: "Thinking", reading: "Reading the material", remembering: "Checking what you know" } as const;

// The app window is served from tauri://localhost; the engine lives on the Mac's loopback.
const API = "__TAURI_INTERNALS__" in window ? "http://127.0.0.1:47815" : "";
const post = (path: string, body?: unknown) => fetch(API + path, { method: "POST", body: body === undefined ? undefined : JSON.stringify(body) });

type Route = { goal: string; lesson: string } | null;
function currentRoute(): Route {
  const [goal, lesson] = location.hash.slice(2).split("/");
  return goal && lesson ? { goal, lesson } : null;
}

function applyEvent(view: LessonView | null, event: LessonEvent): LessonView | null {
  if (event.type === "snapshot") return event.view;
  if (!view) return null;
  switch (event.type) {
    case "busy":
      return { ...view, state: { kind: "working", activity: event.activity } };
    case "text":
      return { ...view, partial: view.partial + event.delta };
    case "message":
      return { ...view, partial: "", messages: [...view.messages, event.message] };
    case "idle":
      return { ...view, partial: "", state: { kind: "ready" } };
    case "failed":
      return { ...view, partial: "", state: { kind: "failed", reason: event.reason } };
  }
}

/** Follows one lesson live; the browser reconnects by itself, and each connection starts with a snapshot. */
function useLesson(goal: string, lesson: string): LessonView | null {
  const [view, setView] = useState<LessonView | null>(null);
  useEffect(() => {
    const source = new EventSource(API + `/api/goals/${goal}/lessons/${lesson}/events`);
    source.onmessage = (e) => setView((v) => applyEvent(v, JSON.parse(e.data) as LessonEvent));
    return () => source.close();
  }, [goal, lesson]);
  return view;
}

function Message({ message }: { message: ViewMessage }) {
  if (message.role === "learner") return <div className="learner">{message.text}</div>;
  return <div className="tutor"><Markdown remarkPlugins={[remarkGfm]}>{message.text}</Markdown></div>;
}

function Status({ state, onRetry }: { state: LessonState; onRetry: () => void }) {
  if (state.kind === "working") {
    return (
      <div className="busy" role="status">
        <span className="busy-dots" aria-hidden="true"><i /><i /><i /></span>
        {ACTIVITY_WORDS[state.activity]}
      </div>
    );
  }
  if (state.kind === "failed") {
    return (
      <div className="failed" role="alert">
        The tutor couldn't answer: {state.reason}
        <button className="chip-button" onClick={onRetry}>Try again</button>
      </div>
    );
  }
  return null;
}

function Lesson({ goal, lesson }: { goal: string; lesson: string }) {
  const view = useLesson(goal, lesson);
  const [draft, setDraft] = useState("");
  const [showVisual, setShowVisual] = useState(false);
  const thread = useRef<HTMLDivElement>(null);
  const api = `/api/goals/${goal}/lessons/${lesson}`;
  const working = view?.state.kind === "working";

  useEffect(() => {
    thread.current?.scrollTo({ top: thread.current.scrollHeight });
  }, [view?.messages.length, view?.partial, view?.state.kind]);

  async function send() {
    const text = draft.trim();
    if (!text || working) return;
    if ((await post(`${api}/turn`, { text })).ok) setDraft("");
  }
  function onKey(e: KeyboardEvent) {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      void send();
    }
  }

  return (
    <div className="lesson">
      <div className="bar">
        <button className="quiet-button" onClick={() => (location.hash = "")}>All goals</button>
        <b>{view ? `Lesson ${view.number}` : ""}</b>
        <button className="quiet-button" data-testid="toggle-visual" style={{ marginLeft: "auto" }} onClick={() => setShowVisual((v) => !v)}>{showVisual ? "Hide visual" : "Show visual"}</button>
      </div>
      {showVisual ? <VisualPanel /> : null}
      <div className="thread" ref={thread}>
        <div className="thread-inner">
          {view?.messages.map((m, i) => <Message key={i} message={m} />)}
          {view?.partial ? <Message message={{ role: "tutor", text: view.partial }} /> : null}
          {view ? <Status state={view.state} onRetry={() => void post(`${api}/retry`)} /> : null}
        </div>
      </div>
      <div className="composer">
        <div className="composer-inner">
          <textarea aria-label="Your answer" placeholder="Type or dictate your thinking" value={draft} onChange={(e) => setDraft(e.target.value)} onKeyDown={onKey} />
          {working ? <button className="quiet-button" onClick={() => void post(`${api}/stop`)}>Stop</button> : <button className="chip-button" disabled={!draft.trim()} onClick={() => void send()}>Send</button>}
        </div>
      </div>
    </div>
  );
}

/** Trial panel: a sandboxed frame with one kit scene. No allow-same-origin, so the scene cannot reach the app or the engine. */
function VisualPanel() {
  const [html, setHtml] = useState<string | null>(null);
  const [height, setHeight] = useState(640);
  useEffect(() => {
    void fetch(`${API}/api/visuals/grant-reset`).then(async (r) => setHtml(await r.text()));
    const onMessage = (e: MessageEvent) => {
      if (e.data?.__t === "height") setHeight(e.data.h as number);
    };
    addEventListener("message", onMessage);
    return () => removeEventListener("message", onMessage);
  }, []);
  return (
    <div className="visual-panel">
      {html === null ? "Loading" : <iframe title="Interactive visual" sandbox="allow-scripts" srcDoc={html} style={{ height }} />}
    </div>
  );
}

function GoalCard({ goal }: { goal: GoalSummary }) {
  const [lessons, setLessons] = useState<LessonSummary[]>([]);
  useEffect(() => {
    void fetch(`${API}/api/goals/${goal.id}/lessons`).then(async (r) => setLessons((await r.json()) as LessonSummary[]));
  }, [goal.id]);
  async function start() {
    const res = await post(`/api/goals/${goal.id}/lessons`);
    const { id } = (await res.json()) as { id: string };
    location.hash = `#/${goal.id}/${id}`;
  }
  return (
    <section className="goal">
      <h2>{goal.title}</h2>
      <button className="chip-button" onClick={() => void start()}>Start the next lesson</button>
      {lessons.length > 0 && (
        <div className="goal-lessons">
          {lessons.map((l) => <button key={l.id} className="lesson-link" onClick={() => (location.hash = `#/${goal.id}/${l.id}`)}>Lesson {l.number}</button>)}
        </div>
      )}
    </section>
  );
}

function Home() {
  const [goals, setGoals] = useState<GoalSummary[] | null>(null);
  useEffect(() => {
    void fetch(`${API}/api/goals`).then(async (r) => setGoals((await r.json()) as GoalSummary[]));
  }, []);
  return (
    <main className="home">
      <h1>What are you learning?</h1>
      {goals?.length === 0 && <p className="empty">No goals yet. Add a folder with a goal.yaml under data/goals.</p>}
      {goals?.map((g) => <GoalCard key={g.id} goal={g} />)}
    </main>
  );
}

type Setup = { hasKey: boolean; debug: boolean };

function KeyScreen({ onSaved }: { onSaved: () => void }) {
  const [key, setKey] = useState("");
  const [error, setError] = useState("");
  async function save() {
    const res = await post("/api/key", { key });
    if (res.ok) onSaved();
    else setError("That did not save. Try again.");
  }
  return (
    <main className="home">
      <h1>Paste your OpenRouter key</h1>
      <p className="empty">It stays in this app's data folder on your Mac.</p>
      <div className="composer-inner">
        <input aria-label="OpenRouter key" data-testid="key-input" type="password" value={key} onChange={(e) => setKey(e.target.value)} style={{ flex: 1, padding: 12, borderRadius: 12, border: "1.5px solid var(--line)", background: "var(--surface)", color: "var(--ink)" }} />
        <button className="chip-button" data-testid="key-save" disabled={!key.trim()} onClick={() => void save()}>Save</button>
      </div>
      {error ? <p className="failed">{error}</p> : null}
    </main>
  );
}

function runDebugBridge() {
  void (async () => {
    for (;;) {
      await new Promise((r) => setTimeout(r, 250));
      const job = (await (await fetch(`${API}/api/debug/next`)).json().catch(() => null)) as { id: number; js: string } | null;
      if (!job) continue;
      let value: unknown;
      try {
        value = await new Function(`return (async () => { ${job.js} })()`)();
      } catch (e) {
        value = { error: String(e) };
      }
      await post("/api/debug/result", { id: job.id, value });
    }
  })().catch((e) => console.error(e));
}

function App() {
  const [route, setRoute] = useState(currentRoute);
  const [setup, setSetup] = useState<Setup | "down" | null>(null);
  useEffect(() => {
    let live = true;
    const tick = async () => {
      try {
        const s = (await (await fetch(`${API}/api/setup`)).json()) as Setup;
        if (!live) return;
        setSetup(s);
        if (s.debug) runDebugBridge();
      } catch (e) {
        console.error("engine unreachable", e);
        if (live) {
          setSetup("down");
          setTimeout(tick, 500);
        }
      }
    };
    void tick();
    return () => { live = false; };
  }, []);
  useEffect(() => {
    const onChange = () => setRoute(currentRoute());
    addEventListener("hashchange", onChange);
    return () => removeEventListener("hashchange", onChange);
  }, []);
  const screen = route ? <Lesson key={`${route.goal}/${route.lesson}`} goal={route.goal} lesson={route.lesson} /> : <Home />;
  if (setup === "down" || setup === null) return <main className="home"><h1>Starting Flawlezz</h1><p className="empty">Waiting for the engine on your Mac.</p></main>;
  if (!setup.hasKey) return <KeyScreen onSaved={() => setSetup({ ...setup, hasKey: true })} />;
  return screen;
}

createRoot(document.getElementById("root")!).render(<App />);
