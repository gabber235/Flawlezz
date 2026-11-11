import { useEffect, useMemo, useRef } from "react";
import type { VisualPart } from "@flawlezz/protocol";
import kit from "./kit.js?raw";
import font from "@fontsource-variable/lexend/files/lexend-latin-wght-normal.woff2?inline";
import { currentTheme, visualDocument } from "./frame.ts";
import "./visual.css";

interface VisualPaneProps {
  readonly visual: VisualPart;
  readonly onClose: () => void;
  /** The scene threw or could not be drawn. */
  readonly onProblem: (problem: string) => void;
}

/**
 * A visual beside the chat. The tutor's scene runs in a sandboxed frame with no network and
 * no way into the app; only error reports come back out.
 */
export function VisualPane({ visual, onClose, onProblem }: VisualPaneProps) {
  const frame = useRef<HTMLIFrameElement>(null);
  const document = useMemo(() => visualDocument({ code: visual.code, kit, theme: currentTheme(), font }), [visual.code]);
  const latest = useRef(onProblem);
  latest.current = onProblem;

  useEffect(() => {
    const listen = (event: MessageEvent) => {
      if (event.source !== frame.current?.contentWindow) return;
      const data: unknown = event.data;
      if (data && typeof data === "object" && "kit" in data && data.kit === "error" && "message" in data) latest.current(String(data.message));
    };
    window.addEventListener("message", listen);
    return () => window.removeEventListener("message", listen);
  }, []);

  return (
    <aside className="visual-pane" aria-label={visual.title}>
      <header className="visual-pane-bar">
        <span className="visual-pane-title">{visual.title}</span>
        <button className="visual-pane-close" type="button" onClick={onClose} aria-label="Put the visual away">
          <svg viewBox="0 0 12 12" aria-hidden>
            <path d="M2 2l8 8M10 2l-8 8" />
          </svg>
        </button>
      </header>
      <iframe key={visual.code} ref={frame} className="visual-frame" title={visual.title} sandbox="allow-scripts" srcDoc={document} />
    </aside>
  );
}

/** Where a visual was shown in the chat: tap to bring it back. */
export function VisualCard({ title, showing, onShow }: { title: string; showing: boolean; onShow: () => void }) {
  return (
    <button className="visual-card" type="button" data-showing={showing || undefined} onClick={onShow} disabled={showing}>
      <span className="visual-card-glyph" aria-hidden>
        <svg viewBox="0 0 20 20">
          <rect x="2" y="11" width="4" height="7" rx="1" />
          <rect x="8" y="6" width="4" height="12" rx="1" />
          <rect x="14" y="2" width="4" height="16" rx="1" />
        </svg>
      </span>
      <span className="visual-card-title">{title}</span>
      <span className="visual-card-state">{showing ? "Showing" : "Show again"}</span>
    </button>
  );
}
