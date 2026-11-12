import katex from "katex";
import type { PadSentPart } from "@flawlezz/protocol";
import "katex/dist/katex.min.css";

/** The learner's lines from a pad, in the chat on their side, typeset the way they wrote them. */
export function PadSentCard({ part }: { part: PadSentPart }) {
  return (
    <div className="pad-sent" aria-label="Sent from the pad">
      {part.lines.map((line, i) => (
        <span key={i} dangerouslySetInnerHTML={{ __html: katex.renderToString(line, { throwOnError: false, output: "htmlAndMathml" }) }} />
      ))}
    </div>
  );
}
