import { useRef, useState } from "react";
import type { Drawing, Pad } from "@flawlezz/protocol";
import { readDraft, saveDraft } from "./drafts.ts";
import { drawingPng, sameDrawing, type Stroke } from "./ink.ts";
import { InkCanvas, type InkTool } from "./InkCanvas.tsx";
import { TypedLines, type Line } from "./TypedLines.tsx";
import { padLines, padSent, type PadSend } from "./workspace.ts";
import "./pad.css";

/** What Send takes: the typed lines, and handwriting with the picture the tutor sees. */
export type PadSending = { readonly lines: readonly string[]; readonly handwriting?: { readonly drawing: Drawing; readonly png: string } };

interface PadViewProps {
  readonly pad: Pad;
  readonly draftKey: string;
  /** What was sent from this showing, oldest first. */
  readonly sends: readonly PadSend[];
  /** Sends the working; false when the engine refused (the reason shows in the chat). */
  readonly onSend?: (sending: PadSending) => Promise<boolean>;
  /** The tutor is replying: Send waits, since it asks for a reply. */
  readonly replying: boolean;
  /** An earlier chat: the working as it was sent. */
  readonly readOnly?: boolean;
  /** The tutor's model reads pictures, so handwriting can go to it. */
  readonly canWrite: boolean;
}

interface Draft {
  readonly lines: readonly string[];
  readonly strokes: readonly Stroke[];
}

/** A draft as saved now, or the typed lines alone as saved before handwriting. */
function asDraft(saved: unknown): Draft | undefined {
  const isLines = (value: unknown): value is string[] => Array.isArray(value) && value.every((line) => typeof line === "string");
  if (isLines(saved)) return { lines: saved, strokes: [] };
  if (!saved || typeof saved !== "object" || !("lines" in saved) || !("strokes" in saved)) return undefined;
  const { lines, strokes } = saved;
  return isLines(lines) && Array.isArray(strokes) && strokes.every((s) => Array.isArray(s) && s.every((n) => typeof n === "number")) ? { lines, strokes } : undefined;
}

/** The pad: the learner works something out in typed formula lines, by hand, or both, and sends it to the tutor. */
export function PadView({ pad, draftKey, sends, onSend, replying, readOnly = false, canWrite }: PadViewProps) {
  const nextKey = useRef(0);
  const line = (latex: string): Line => ({ key: nextKey.current++, latex });
  const [start] = useState(() => {
    const draft = readOnly ? undefined : readDraft(draftKey, (saved): saved is Draft => asDraft(saved) !== undefined);
    const saved = draft ? asDraft(draft) : undefined;
    return { lines: padLines(pad, sends, saved?.lines), strokes: saved?.strokes ?? padSent(sends).strokes ?? [] };
  });
  const [lines, setLines] = useState<readonly Line[]>(() => start.lines.map(line));
  const [strokes, setStrokes] = useState<readonly Stroke[]>(start.strokes);
  const [undo, setUndo] = useState<readonly (readonly Stroke[])[]>([]);
  const writable = canWrite || strokes.length > 0;
  const [mode, setMode] = useState<"type" | "write">(() => (start.strokes.length > 0 && start.lines.every((l) => l.trim() === "") ? "write" : "type"));
  const [tool, setTool] = useState<InkTool>("pen");
  const [sending, setSending] = useState(false);

  const save = (next: { lines?: readonly Line[]; strokes?: readonly Stroke[] }) => saveDraft(draftKey, { lines: (next.lines ?? lines).map((l) => l.latex), strokes: next.strokes ?? strokes });
  const changeLines = (next: readonly Line[]) => {
    setLines(next);
    save({ lines: next });
  };
  const changeStrokes = (next: readonly Stroke[]) => {
    setUndo((past) => [...past.slice(-50), strokes]);
    setStrokes(next);
    save({ strokes: next });
  };
  const stepBack = () => {
    const previous = undo.at(-1);
    if (!previous) return;
    setUndo(undo.slice(0, -1));
    setStrokes(previous);
    save({ strokes: previous });
  };

  const written = lines.map((l) => l.latex.trim()).filter(Boolean);
  const ink = canWrite ? strokes : [];
  // The tutor already has what was sent; Send carries only what changed since.
  const before = padSent(sends);
  const newLines = written.length > 0 && written.join("\n") !== (before.lines ?? []).join("\n");
  const newInk = ink.length > 0 && !sameDrawing(before.strokes ?? [], ink);
  const sent = sends.length > 0 && !newLines && !newInk;
  const canSend = !readOnly && onSend !== undefined && !replying && !sending && (newLines || newInk);

  const send = async () => {
    if (!canSend) return;
    setSending(true);
    try {
      const handwriting = newInk ? { drawing: { strokes: ink }, png: await drawingPng({ strokes: ink }) } : undefined;
      if (await onSend({ lines: newLines ? written : [], ...(handwriting ? { handwriting } : {}) })) saveDraft(draftKey, null);
    } finally {
      setSending(false);
    }
  };

  const keys = (event: React.KeyboardEvent) => {
    if (event.key === "Enter" && event.metaKey) void send();
    else if (mode === "write" && event.key === "z" && (event.metaKey || event.ctrlKey) && !event.shiftKey) {
      event.preventDefault();
      stepBack();
    }
  };

  return (
    <div className="pad" data-mode={mode} onKeyDown={keys}>
      {writable && (
        <div className="pad-modes" role="tablist" aria-label="How to write">
          {(["type", "write"] as const).map((each) => (
            <button key={each} type="button" role="tab" className="pad-mode" aria-selected={mode === each} onClick={() => setMode(each)}>
              {each === "type" ? "Type" : "Write"}
              {mode !== each && (each === "type" ? written.length > 0 : strokes.length > 0) && <span className="pad-mode-dot" aria-label="has work" />}
            </button>
          ))}
        </div>
      )}
      {mode === "type" ? (
        <TypedLines lines={lines} onChange={changeLines} newLine={() => line("")} readOnly={readOnly} />
      ) : (
        <>
          <InkCanvas strokes={strokes} onChange={changeStrokes} tool={tool} readOnly={readOnly} label={strokes.length > 0 ? "Your handwriting" : "A page to write on"} />
          {!readOnly && (
            <div className="pad-tools" role="toolbar" aria-label="Writing tools">
              {(["pen", "eraser"] as const).map((each) => (
                <button key={each} type="button" className="pad-tool" aria-pressed={tool === each} onClick={() => setTool(each)}>
                  {each === "pen" ? <PenGlyph /> : <EraserGlyph />}
                  {each === "pen" ? "Pen" : "Eraser"}
                </button>
              ))}
              <button type="button" className="pad-tool" disabled={undo.length === 0} onClick={stepBack} title="Undo (Cmd Z)">
                <UndoGlyph />
                Undo
              </button>
              <button type="button" className="pad-tool" disabled={strokes.length === 0} onClick={() => changeStrokes([])}>
                Clear
              </button>
            </div>
          )}
        </>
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
          ) : mode === "type" ? (
            "One step per line. Enter starts the next."
          ) : (
            "Write with a Pencil, a finger or the mouse."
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

function PenGlyph() {
  return (
    <svg viewBox="0 0 16 16" aria-hidden>
      <path d="M3 13l1-3.5L11 2.5a1.4 1.4 0 012 2L6 11.5z" />
    </svg>
  );
}

function EraserGlyph() {
  return (
    <svg viewBox="0 0 16 16" aria-hidden>
      <path d="M7 13.5h6.5M3 9.5l6-6 4 4-5.5 5.5H6zM5.5 7l3.5 3.5" />
    </svg>
  );
}

function UndoGlyph() {
  return (
    <svg viewBox="0 0 16 16" aria-hidden>
      <path d="M5 4L2 7l3 3M2.5 7H10a3.5 3.5 0 010 7H8" />
    </svg>
  );
}
