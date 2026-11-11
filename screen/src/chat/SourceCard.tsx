import type { SourcePart } from "@flawlezz/protocol";
import { openInBrowser } from "../platform.ts";
import "./source.css";

/**
 * A quote the tutor showed. The app checked it word for word before it got here, so it reads
 * as the source speaking: the original first, a translation under it, and where it is from.
 */
export function SourceCard({ source }: { source: SourcePart }) {
  const { origin } = source;
  return (
    <figure className="source-card">
      <blockquote className="source-quote">{source.quote}</blockquote>
      {source.translation && <p className="source-translation">{source.translation}</p>}
      <figcaption className="source-from">
        <span className="source-check" aria-hidden />
        {origin.kind === "material" ? (
          <span>
            <strong>{origin.name}</strong>, {origin.where}
          </span>
        ) : (
          <button className="source-link" type="button" onClick={() => void openInBrowser(origin.url)}>
            <strong>{origin.title}</strong>, {origin.site}
          </button>
        )}
        <span className="sr-only">Checked word for word against the source.</span>
      </figcaption>
    </figure>
  );
}
