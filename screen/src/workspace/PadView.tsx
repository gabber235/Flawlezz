import { lazy, Suspense, useEffect, useRef, useState } from "react";
import type { MathfieldElement } from "mathlive";
import type { Pad } from "@flawlezz/protocol";
import { readDraft, saveDraft } from "./drafts.ts";
import { padLines, type PadSend } from "./workspace.ts";
import "./pad.css";

interface PadViewProps {
  readonly pad: Pad;
  readonly draftKey: string;
  /** What was sent from this showing, oldest first. */
  readonly sends: readonly PadSend[];
  /** Sends the lines; false when the engine refused (the reason shows in the chat). */
  readonly onSend?: (lines: readonly string[]) => Promise<boolean>;
  /** The tutor is replying: Send waits, since it asks for a reply. */
  readonly replying: boolean;
  /** An earlier chat: the lines as they were sent. */
  readonly readOnly?: boolean;
}

interface Line {
  readonly key: number;
  readonly latex: string;
}

// MathLive is large and only runs in a browser, so it loads when a pad first opens.
const MathLine = lazy(() => import("./MathLine.tsx"));

const isLines = (saved: unknown): saved is string[] => Array.isArray(saved) && saved.every((line) => typeof line === "string");

/** The formula pad: the learner works something out a line at a time, and sends it to the tutor. */
export function PadView({ pad, draftKey, sends, onSend, replying, readOnly = false }: PadViewProps) {
  const nextKey = useRef(0);
  const line = (latex: string): Line => ({ key: nextKey.current++, latex });
  const [lines, setLines] = useState<readonly Line[]>(() => padLines(pad, sends, readOnly ? undefined : readDraft(draftKey, isLines)).map(line));
  const fields = useRef(new Map<number, MathfieldElement>());
  const [focus, setFocus] = useState<{ key: number; at: "start" | "end" }>();
  const [sending, setSending] = useState(false);

  useEffect(() => {
    if (!focus) return;
    // Just after: the move often starts inside MathLive's own key handling, which keeps focus where it was.
    const timer = setTimeout(() => {
      const field = fields.current.get(focus.key);
      if (!field) return;
      field.focus();
      field.position = focus.at === "start" ? 0 : field.lastOffset;
      setFocus(undefined);
    });
    return () => clearTimeout(timer);
  }, [focus, lines]);

  const change = (next: readonly Line[]) => {
    setLines(next);
    saveDraft(draftKey, next.map((l) => l.latex));
  };
  const insertAfter = (index: number) => {
    const added = line("");
    change([...lines.slice(0, index + 1), added, ...lines.slice(index + 1)]);
    setFocus({ key: added.key, at: "start" });
  };
  const remove = (index: number) => {
    if (lines.length === 1) return;
    change(lines.filter((_, i) => i !== index));
    const previous = lines[Math.max(0, index - 1)]!;
    setFocus({ key: index === 0 ? lines[1]!.key : previous.key, at: "end" });
  };
  const leave = (index: number, direction: "up" | "down") => {
    const target = lines[direction === "up" ? index - 1 : index + 1];
    if (target) setFocus({ key: target.key, at: direction === "up" ? "end" : "start" });
  };

  const written = lines.map((l) => l.latex.trim()).filter(Boolean);
  const lastSent = sends.at(-1)?.part.lines;
  const sent = lastSent !== undefined && lastSent.join("\n") === written.join("\n");
  const canSend = !readOnly && onSend !== undefined && !replying && !sending && written.length > 0 && !sent;

  const send = async () => {
    if (!canSend) return;
    setSending(true);
    if (await onSend(written)) saveDraft(draftKey, null);
    setSending(false);
  };

  return (
    <div className="pad" onKeyDown={(event) => event.key === "Enter" && event.metaKey && void send()}>
      <Suspense fallback={<p className="pad-status">Opening the pad…</p>}>
      <ol className="pad-lines">
        {lines.map((l, index) => (
          <li key={l.key} className="pad-line">
            <MathLine
              value={l.latex}
              label={`Line ${index + 1}`}
              readOnly={readOnly}
              onChange={(latex) => change(lines.map((other) => (other.key === l.key ? { ...other, latex } : other)))}
              onEnter={() => insertAfter(index)}
              onRemove={() => remove(index)}
              onLeave={(direction) => leave(index, direction)}
              fieldRef={(field) => (field ? fields.current.set(l.key, field) : fields.current.delete(l.key))}
            />
          </li>
        ))}
      </ol>
      </Suspense>
      {!readOnly && (
        <button type="button" className="pad-add" onClick={() => insertAfter(lines.length - 1)}>
          <svg viewBox="0 0 12 12" aria-hidden>
            <path d="M6 2v8M2 6h8" />
          </svg>
          New line
        </button>
      )}
      <div className="pad-foot">
        <p className="pad-status" aria-live="polite">
          {readOnly ? (sends.length > 0 ? "Sent to the tutor." : "Not sent.") : sent ? (
            <>
              <svg viewBox="0 0 16 16" aria-hidden>
                <path d="M3.5 8.5l3 3 6-7" />
              </svg>
              Sent. The tutor answers in the chat.
            </>
          ) : (
            "One step per line. Enter starts the next."
          )}
        </p>
        {!readOnly && (
          <button type="button" className="press-button pad-send" disabled={!canSend} onClick={() => void send()} title="Send (Cmd Enter)">
            Send
          </button>
        )}
      </div>
    </div>
  );
}
