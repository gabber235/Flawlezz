import type { LessonId, Library } from "@flawlezz/protocol";
import "./lesson.css";

interface LessonCardProps {
  readonly id: LessonId;
  readonly library: Library;
  readonly onOpen: (lesson: LessonId) => void;
  readonly onResume: (lesson: LessonId) => void;
}

/**
 * A lesson in the main chat, drawn live from the library: a way back in while it runs or is
 * paused, and one quiet line once it is finished.
 */
export function LessonCard({ id, library, onOpen, onResume }: LessonCardProps) {
  const lesson = library.lessons.find((l) => l.id === id);
  if (!lesson) return null;
  const { status } = lesson;

  if (status.kind === "finished") {
    const learned = status.learned.flatMap((unitId) => library.units.find((u) => u.id === unitId) ?? []);
    return (
      <details className="reading-done lesson-done">
        <summary>
          <span className="reading-check" aria-hidden />
          <span>
            Finished <strong>{lesson.title}</strong>
          </span>
        </summary>
        <p className="lesson-done-summary">{status.summary}</p>
        <div className="reading-chips">
          {learned.map((unit) => (
            <span key={unit.id} className="reading-chip lesson-learned-chip">
              {unit.title}
            </span>
          ))}
        </div>
      </details>
    );
  }

  const open = status.kind === "open";
  return (
    <div className="lesson-card" data-status={status.kind}>
      <div className="lesson-card-text">
        <span className="kick">{open ? "Lesson" : "Paused lesson"}</span>
        <strong className="lesson-card-title">{lesson.title}</strong>
        <span className="lesson-card-meta">about {lesson.minutes} minutes</span>
      </div>
      <button className="press-button" type="button" onClick={() => (open ? onOpen(id) : onResume(id))}>
        {open ? "Go to lesson" : "Continue"}
      </button>
    </div>
  );
}
