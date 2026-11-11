import { useEffect, useRef, useState, type KeyboardEvent } from "react";
import { createRoot } from "react-dom/client";
import Markdown from "react-markdown";
import remarkGfm from "remark-gfm";
import type { GoalSummary } from "../goal.ts";
import type { LessonEvent, LessonState, LessonSummary, LessonView, ViewMessage } from "../lesson.ts";

const ACTIVITY_WORDS = { thinking: "Thinking", reading: "Reading the material", remembering: "Checking what you know" } as const;

const post = (path: string, body?: unknown) => fetch(path, { method: "POST", body: body === undefined ? undefined : JSON.stringify(body) });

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
    const source = new EventSource(`/api/goals/${goal}/lessons/${lesson}/events`);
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
      </div>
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

function GoalCard({ goal }: { goal: GoalSummary }) {
  const [lessons, setLessons] = useState<LessonSummary[]>([]);
  useEffect(() => {
    void fetch(`/api/goals/${goal.id}/lessons`).then(async (r) => setLessons((await r.json()) as LessonSummary[]));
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
    void fetch("/api/goals").then(async (r) => setGoals((await r.json()) as GoalSummary[]));
  }, []);
  return (
    <main className="home">
      <h1>What are you learning?</h1>
      {goals?.length === 0 && <p className="empty">No goals yet. Add a folder with a goal.yaml under data/goals.</p>}
      {goals?.map((g) => <GoalCard key={g.id} goal={g} />)}
    </main>
  );
}

function App() {
  const [route, setRoute] = useState(currentRoute);
  useEffect(() => {
    const onChange = () => setRoute(currentRoute());
    addEventListener("hashchange", onChange);
    return () => removeEventListener("hashchange", onChange);
  }, []);
  return route ? <Lesson key={`${route.goal}/${route.lesson}`} goal={route.goal} lesson={route.lesson} /> : <Home />;
}

createRoot(document.getElementById("root")!).render(<App />);
