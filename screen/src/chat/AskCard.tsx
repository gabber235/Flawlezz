import { useId, useState, type FormEvent, type ReactNode } from "react";
import type { LockedAnswer } from "./TutorText.tsx";

export type AnswerKind = "text" | "number" | "long";

interface AskCardProps {
  /** The question, as the tutor wrote it (its label and text). */
  readonly children?: ReactNode;
  readonly kind: AnswerKind;
  /** The locked answer, once given. */
  readonly answer?: LockedAnswer;
  /** Locks an answer in. Absent while the tutor is replying or for older questions. */
  readonly onAnswer?: (answer: LockedAnswer) => Promise<boolean>;
}

/**
 * A question the tutor asked. The app owns the frame: the answer box, the lock that keeps an
 * answer once given, and an "I don't know" that is always there. The tutor owns the question.
 * No verdict shows here; whatever the tutor makes of the answer comes in its next reply.
 */
export function AskCard({ children, kind, answer, onAnswer }: AskCardProps) {
  const [draft, setDraft] = useState("");
  const [locking, setLocking] = useState(false);
  const field = useId();
  const open = !answer && onAnswer !== undefined && !locking;

  async function lock(next: LockedAnswer) {
    if (!onAnswer || locking) return;
    setLocking(true);
    // On success the answer arrives from the engine and replaces the form; on failure the form opens again.
    if (!(await onAnswer(next))) setLocking(false);
  }
  const submit = (event: FormEvent) => {
    event.preventDefault();
    if (draft.trim()) void lock({ text: draft.trim() });
  };

  return (
    <div className="ask" data-locked={answer ? true : undefined}>
      {children}
      {answer ? (
        <div className="ask-locked" aria-label="Your locked answer">
          <span className="ask-lock" aria-hidden />
          {answer.dontKnow ? <span className="ask-unsure">Not sure yet, and that's fine</span> : <span className="ask-answer">{answer.text}</span>}
        </div>
      ) : (
        <form className="ask-form" onSubmit={submit}>
          <label className="sr-only" htmlFor={field}>
            Your answer
          </label>
          {kind === "long" ? (
            <textarea id={field} className="field ask-field" rows={3} value={draft} disabled={!open} onChange={(event) => setDraft(event.target.value)} placeholder="Your answer, in your own words" />
          ) : (
            <input
              id={field}
              className="field ask-field"
              value={draft}
              disabled={!open}
              inputMode={kind === "number" ? "decimal" : "text"}
              autoComplete="off"
              onChange={(event) => setDraft(event.target.value)}
              placeholder={kind === "number" ? "A number" : "Your answer"}
            />
          )}
          <div className="ask-actions">
            <button className="press-button" type="submit" disabled={!open || !draft.trim()}>
              Lock in
            </button>
            <button className="text-button" type="button" disabled={!open} onClick={() => void lock({ text: "", dontKnow: true })}>
              I don't know
            </button>
          </div>
        </form>
      )}
    </div>
  );
}
