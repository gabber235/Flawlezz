import { useEffect, useMemo, useState } from "react";
import type { Lesson, Library } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ConversationPane } from "../chat/ConversationPane.tsx";
import { WorldMap } from "../map/WorldMap.tsx";
import { layoutWorld, viewOf } from "../map/world.ts";
import "./lesson.css";

interface LessonPlaceProps {
  readonly client: EngineClient;
  readonly lesson: Lesson;
  readonly library: Library;
  /** Back to the main chat, once the lesson is finished. */
  readonly onDone: () => void;
}

/**
 * A lesson: its own place. It opens on the map, zooming from the whole world to today's idea,
 * then the conversation takes over. When the tutor finishes it, the map takes the whole
 * window and what was learned lights up.
 */
export function LessonPlace({ client, lesson, library, onDone }: LessonPlaceProps) {
  const [intro, setIntro] = useState(true);
  const finished = lesson.status.kind === "finished";
  return (
    <div className="lesson place" data-place="lesson">
      <header className="lesson-bar" data-tauri-drag-region>
        {!finished && (
          <button className="lesson-stop" type="button" onClick={() => void client.send({ type: "stop-lesson", lesson: lesson.id })}>
            Stop
          </button>
        )}
        <span className="lesson-bar-title" data-tauri-drag-region>
          <span className="lesson-bar-kick">Lesson</span>
          {lesson.title}
        </span>
        <span className="lesson-bar-time">about {lesson.minutes} min</span>
      </header>
      <ConversationPane client={client} conversationId={lesson.conversation} library={library} />
      {intro && !finished && <LessonOpening lesson={lesson} library={library} onDone={() => setIntro(false)} />}
      {finished && <MapMoment lesson={lesson} library={library} onDone={onDone} />}
    </div>
  );
}

/** Milliseconds since mount, in steps: how many of `times` have passed. */
function useStage(times: readonly number[]): number {
  const [stage, setStage] = useState(0);
  const key = times.join(",");
  useEffect(() => {
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    if (reduced) {
      setStage(times.length);
      return;
    }
    const timers = times.map((time, index) => setTimeout(() => setStage(index + 1), time));
    return () => timers.forEach(clearTimeout);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key]);
  return stage;
}

/** The whole world first, then a glide to today's idea and why it is next; any key or click skips it. */
function LessonOpening({ lesson, library, onDone }: { lesson: Lesson; library: Library; onDone: () => void }) {
  const world = useMemo(() => layoutWorld(library, lesson.idea), [library, lesson.idea]);
  const idea = library.units.find((u) => u.id === lesson.idea);
  // Today's idea among its neighbours: what it builds on and what builds on it.
  const near = useMemo(() => {
    const next = library.units.filter((u) => u.needs.includes(lesson.idea)).map((u) => u.id);
    return viewOf(world, [lesson.idea, ...(idea?.needs ?? []), ...next]);
  }, [world, library.units, lesson.idea, idea]);
  // 0: the world; 1: gliding in; 2: the caption; 3: leaving; 4: gone.
  const stage = useStage([500, 1500, 4200, 4700]);
  useEffect(() => {
    if (stage >= 4) onDone();
  }, [stage, onDone]);
  useEffect(() => {
    const skip = () => onDone();
    window.addEventListener("keydown", skip);
    return () => window.removeEventListener("keydown", skip);
  }, [onDone]);

  return (
    <div className="lesson-overlay" data-leaving={stage >= 3 || undefined} onClick={onDone}>
      <WorldMap world={world} knowledge={library.knowledge} camera={stage >= 1 ? near : world.bounds} glide={1300} focus={lesson.idea} label={`Your map, zooming in on today's idea: ${idea?.title ?? lesson.title}`} />
      <div className="lesson-caption" data-shown={stage >= 2 || undefined}>
        <span className="kick">Today</span>
        <strong className="lesson-caption-title">{lesson.title}</strong>
        <span className="lesson-caption-why">{lesson.why}</span>
      </div>
    </div>
  );
}

/**
 * The end of a lesson, the biggest moment in the app: close on what was learned, light it up
 * one idea at a time, then pull out to the whole world so the learner sees it in its place.
 */
function MapMoment({ lesson, library, onDone }: { lesson: Lesson; library: Library; onDone: () => void }) {
  const learned = lesson.status.kind === "finished" ? lesson.status.learned : [];
  const summary = lesson.status.kind === "finished" ? lesson.status.summary : "";
  const world = useMemo(() => layoutWorld(library, lesson.idea), [library, lesson.idea]);
  const close = useMemo(() => viewOf(world, learned.length > 0 ? learned : [lesson.idea]), [world, learned, lesson.idea]);
  const lightAt = learned.map((_, index) => 700 + index * 420);
  const pullOut = (lightAt.at(-1) ?? 700) + 1100;
  const stage = useStage([...lightAt, pullOut, pullOut + 1500]);
  const litCount = Math.min(stage, learned.length);
  const lit = useMemo(() => new Set(learned.slice(0, litCount)), [learned, litCount]);
  const before = useMemo(() => new Set(learned.slice(litCount)), [learned, litCount]);
  const pulledOut = stage > learned.length;
  const settled = stage > learned.length + 1;

  return (
    <div className="lesson-overlay lesson-moment">
      <WorldMap world={world} knowledge={library.knowledge} camera={pulledOut ? world.bounds : close} glide={1500} lit={lit} before={before} label={`Your map: ${learned.length} ideas from this lesson are yours now`} />
      <div className="lesson-moment-panel" data-shown={settled || undefined}>
        <span className="kick">Lesson done</span>
        <strong className="lesson-moment-title">{learned.length === 1 ? "One more idea is yours" : `${learned.length} more ideas are yours`}</strong>
        <span className="lesson-moment-summary">{summary}</span>
        <button className="press-button" type="button" onClick={onDone} disabled={!settled}>
          Back to chat
        </button>
      </div>
    </div>
  );
}
