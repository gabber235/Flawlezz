import katex from "katex";
import { padChange, type PadSentPart } from "@flawlezz/protocol";
import { bounds, paintOrder, strokePath } from "./ink.ts";
import "katex/dist/katex.min.css";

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
		<div className="pad-sent" aria-label="Sent from the pad">
			{box && (
				<svg
					className="pad-sent-ink"
					viewBox={`${box.x} ${box.y} ${box.width} ${box.height}`}
					style={{ aspectRatio: `${box.width} / ${box.height}` }}
					role="img"
					aria-label="Handwriting"
				>
					{paintOrder(strokes).map((stroke, i) => (
						<path
							key={i}
							data-pen={stroke.pen}
							d={strokePath(stroke.points, stroke.pen)}
						/>
					))}
				</svg>
			)}
			{change.lines &&
				part.lines.map((line, i) => (
					<span
						key={i}
						// biome-ignore lint/security/noDangerouslySetInnerHtml: KaTeX's own output for the learner's typed line, which KaTeX escapes; the typeset math is only available as markup.
						dangerouslySetInnerHTML={{
							__html: katex.renderToString(line, {
								throwOnError: false,
								output: "htmlAndMathml",
							}),
						}}
					/>
				))}
			{wiped.map((note) => (
				<small key={note} className="pad-sent-note">
					{note}
				</small>
			))}
		</div>
	);
}
