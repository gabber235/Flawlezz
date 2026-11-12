import katex from "katex";
import type { PadSentPart } from "@flawlezz/protocol";
import { bounds, paintOrder, sameDrawing, strokePath } from "./ink.ts";
import "katex/dist/katex.min.css";

/**
 * The learner's working from a pad, in the chat on their side. A send is the whole pad; the card
 * shows what changed since `before`, the send from this pad ahead of it, so a second send does
 * not repeat the first.
 */
export function PadSentCard({ part, before }: { readonly part: PadSentPart; readonly before?: PadSentPart }) {
  const strokes = part.drawing?.strokes ?? [];
  const linesChanged = !before || before.lines.join("\n") !== part.lines.join("\n");
  const inkChanged = !before || !sameDrawing(before.drawing?.strokes ?? [], strokes);
  const box = inkChanged ? bounds(strokes, 12) : undefined;
  const wiped = [inkChanged && strokes.length === 0 && before?.drawing ? "Wiped the handwriting" : undefined, linesChanged && part.lines.length === 0 && before && before.lines.length > 0 ? "Removed the typed lines" : undefined].filter(Boolean);
  return (
    <div className="pad-sent" aria-label="Sent from the pad">
      {box && (
        <svg className="pad-sent-ink" viewBox={`${box.x} ${box.y} ${box.width} ${box.height}`} style={{ aspectRatio: `${box.width} / ${box.height}` }} role="img" aria-label="Handwriting">
          {paintOrder(strokes).map((stroke, i) => (
            <path key={i} data-pen={stroke.pen} d={strokePath(stroke.points, stroke.pen)} />
          ))}
        </svg>
      )}
      {linesChanged &&
        part.lines.map((line, i) => <span key={i} dangerouslySetInnerHTML={{ __html: katex.renderToString(line, { throwOnError: false, output: "htmlAndMathml" }) }} />)}
      {wiped.map((note) => (
        <small key={note} className="pad-sent-note">
          {note}
        </small>
      ))}
    </div>
  );
}
