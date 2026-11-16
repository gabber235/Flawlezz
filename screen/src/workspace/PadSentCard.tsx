import katex from "katex";
import { padChange, type PadSentPart } from "@flawlezz/protocol";
import { bounds, paintOrder, strokePath } from "./ink.ts";
import "katex/dist/katex.min.css";

/** Each line with a key from its text and how many times that text came before. */
function keyedByRepeat(lines: readonly string[]) {
	const seen = new Map<string, number>();
	return lines.map((line) => {
		const repeat = seen.get(line) ?? 0;
		seen.set(line, repeat + 1);
		return { key: `${repeat} ${line}`, line };
	});
}

/**
 * The learner's working from a pad, in the chat on their side. A send is the whole pad; the card
 * shows what changed since `before`, the send from this pad ahead of it, so a second send does
 * not repeat the first.
 */
export function PadSentCard({
	part,
	before,
}: {
	readonly part: PadSentPart;
	readonly before?: PadSentPart;
}) {
	const strokes = part.drawing?.strokes ?? [];
	// Strokes and lines carry no ids. A sent pad never changes, so a stroke is known by when it was
	// drawn, and a line by its LaTeX and which repeat of it it is.
	const drawnAt = new Map(strokes.map((stroke, order) => [stroke, order]));
	const lines = keyedByRepeat(part.lines);
	const change = padChange(before, part);
	const box = change.drawing ? bounds(strokes, 12) : undefined;
	const wiped = [
		change.drawing && strokes.length === 0
			? "Wiped the handwriting"
			: undefined,
		change.lines && part.lines.length === 0
			? "Removed the typed lines"
			: undefined,
	].filter(Boolean);
	return (
		// biome-ignore lint/a11y/useSemanticElements: a card of sent work in the chat, not a set of form controls, which a fieldset is for
		<div className="pad-sent" role="group" aria-label="Sent from the pad">
			{box !== undefined && (
				<svg
					className="pad-sent-ink"
					viewBox={`${box.x} ${box.y} ${box.width} ${box.height}`}
					style={{ aspectRatio: `${box.width} / ${box.height}` }}
					role="img"
					aria-label="Handwriting"
				>
					{paintOrder(strokes).map((stroke) => (
						<path
							key={drawnAt.get(stroke)}
							data-pen={stroke.pen}
							d={strokePath(stroke.points, stroke.pen)}
						/>
					))}
				</svg>
			)}
			{change.lines
				? lines.map(({ key, line }) => (
						<span
							key={key}
							// biome-ignore lint/security/noDangerouslySetInnerHtml: KaTeX's own output for the learner's typed line, which KaTeX escapes; the typeset math is only available as markup.
							dangerouslySetInnerHTML={{
								__html: katex.renderToString(line, {
									throwOnError: false,
									output: "htmlAndMathml",
								}),
							}}
						/>
					))
				: null}
			{wiped.map((note) => (
				<small key={note} className="pad-sent-note">
					{note}
				</small>
			))}
		</div>
	);
}
