import { useEffect, useId, useState, type FormEvent, type ReactNode } from "react";
import type { HeardAnswer, Verdict } from "@flawlezz/protocol";
import { Burst } from "../juice/Burst.tsx";
import { juice, useJuiceOnArrival } from "../juice/juice.ts";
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
  /** While the learner talks with this card open: what their words make of the answer. */
  readonly heard?: HeardAnswer;
}

/**
 * A question the tutor asked. The app owns the frame: the answer box, the lock that keeps an
 * answer once given, and an "I don't know" that is always there. The tutor owns the question.
 * The tutor's verdict, when the answer earned one, lands on the locked answer; the rest of
 * what it makes of the answer comes in its reply.
 */
export function AskCard({ children, kind, answer, onAnswer, heard }: AskCardProps) {
  const [draft, setDraft] = useState(heard?.draft ?? "");
  // What is heard fills the box as it changes; once they stop talking the box keeps it to edit or lock.
  useEffect(() => {
    if (heard?.draft !== undefined) setDraft(heard.draft);
  }, [heard?.draft]);
  const [locking, setLocking] = useState(false);
  const field = useId();
  const open = !answer && onAnswer !== undefined && !locking;
  const verdictSize = answer?.verdict === "spot-on" ? "medium" : "small";
  const verdictArrived = useJuiceOnArrival(answer?.verdict !== undefined, verdictSize);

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
        <div className="ask-locked" aria-label="Your locked answer" data-verdict={answer.verdict}>
          <span className="ask-lock" aria-hidden />
          {answer.dontKnow ? <span className="ask-unsure">Not sure yet, and that's fine</span> : <span className="ask-answer">{answer.text}</span>}
          {answer.verdict && <VerdictMark verdict={answer.verdict} arrived={verdictArrived} />}
        </div>
      ) : (
        <form className="ask-form" onSubmit={submit}>
          {heard && open && (
            <p className="ask-listening" role="status">
              <span className="ask-listening-dot" aria-hidden />
              Listening for your answer
            </p>
          )}
          <label className="sr-only" htmlFor={field}>
            Your answer
          </label>
          {kind === "long" ? (
            <textarea id={field} className="field ask-field" data-heard={(heard?.draft !== undefined && open) || undefined} rows={3} value={draft} disabled={!open} onChange={(event) => setDraft(event.target.value)} placeholder="Your answer, in your own words" />
          ) : (
            <input
              id={field}
              className="field ask-field"
              data-heard={(heard?.draft !== undefined && open) || undefined}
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
            {heard && open && <span className="ask-say">or say “lock it in”</span>}
          </div>
        </form>
      )}
    </div>
  );
}

const verdictWords: Readonly<Record<Verdict, string>> = { "spot-on": "Spot on", close: "Close" };

/**
 * The tutor's verdict on the answer. Spot on is a medium moment (sparks, a chime), close a
 * small one. Read back from an earlier chat it just sits there.
 */
function VerdictMark({ verdict, arrived }: { verdict: Verdict; arrived: boolean }) {
  return (
    <span className="ask-verdict" data-verdict={verdict} data-arrived={arrived || undefined}>
      {arrived && verdict === "spot-on" && juice.size("medium") === "medium" && <Burst size="medium" />}
      <svg viewBox="0 0 16 16" aria-hidden>
        {verdict === "spot-on" ? <path d="M3.5 8.5l3 3 6-7" /> : <path d="M4 8h8" />}
      </svg>
      {verdictWords[verdict]}
    </span>
  );
}
