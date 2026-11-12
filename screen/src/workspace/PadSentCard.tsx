import katex from "katex";
import type { PadSentPart } from "@flawlezz/protocol";
import { bounds, paintOrder, strokePath } from "./ink.ts";
import "katex/dist/katex.min.css";

/** The learner's working from a pad, in the chat on their side: their handwriting and their typed lines, as they made them. */
export function PadSentCard({ part }: { part: PadSentPart }) {
  const box = part.drawing && bounds(part.drawing.strokes, 12);
  return (
    <div className="pad-sent" aria-label="Sent from the pad">
      {part.drawing && box && (
        <svg className="pad-sent-ink" viewBox={`${box.x} ${box.y} ${box.width} ${box.height}`} style={{ aspectRatio: `${box.width} / ${box.height}` }} role="img" aria-label="Handwriting">
          {paintOrder(part.drawing.strokes).map((stroke, i) => (
            <path key={i} data-pen={stroke.pen} d={strokePath(stroke.points, stroke.pen)} />
          ))}
        </svg>
      )}
      {part.lines.map((line, i) => (
        <span key={i} dangerouslySetInnerHTML={{ __html: katex.renderToString(line, { throwOnError: false, output: "htmlAndMathml" }) }} />
      ))}
    </div>
  );
}
