import { useState } from "react";
import type { TutorCodePart } from "@flawlezz/protocol";
import { CodeEditor } from "./CodeEditor.tsx";

/** Code the tutor ran for itself: a small card that opens to the code and what came out. */
export function TutorCodeCard({ part }: { part: TutorCodePart }) {
  const [open, setOpen] = useState(false);
  const { result } = part;
  const status = !result.ok ? "couldn't run" : result.timedOut ? "too long" : result.exit === 0 ? `${Math.max(0.1, result.millis / 1000).toFixed(1)} s` : `exit ${result.exit}`;
  const failed = !result.ok || result.timedOut || result.exit !== 0;
  return (
    <div className="tutor-code" data-open={open || undefined}>
      <button type="button" className="tutor-code-chip" aria-expanded={open} onClick={() => setOpen((was) => !was)}>
        <svg viewBox="0 0 20 20" aria-hidden>
          <path d="M7 5L2 10l5 5M13 5l5 5-5 5" />
        </svg>
        Worked it out in {part.language}
        <span className="tutor-code-status" data-failed={failed || undefined}>
          {status}
        </span>
        <svg className="tutor-code-caret" viewBox="0 0 12 12" aria-hidden>
          <path d="M3 4.5l3 3 3-3" />
        </svg>
      </button>
      {open && (
        <div className="tutor-code-body">
          {Object.entries(part.files).map(([path, contents]) => (
            <div key={path} className="tutor-code-file">
              <span className="tutor-code-path">{path}</span>
              <div className="tutor-code-editor">
                <CodeEditor filename={path} value={contents} readOnly label={`${path}, code the tutor ran`} />
              </div>
            </div>
          ))}
          {result.ok ? (
            (result.stdout || result.stderr) && (
              <pre className="workspace-output tutor-code-output">
                {result.stdout}
                {result.stderr && <span className="workspace-stderr">{result.stderr}</span>}
                {result.truncated && <span className="workspace-cut">… cut off here</span>}
              </pre>
            )
          ) : (
            <p className="tutor-code-error">{result.error}</p>
          )}
        </div>
      )}
    </div>
  );
}
