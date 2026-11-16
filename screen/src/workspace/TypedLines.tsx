import { lazy, Suspense, useEffect, useRef, useState } from "react";
import type { MathfieldElement } from "mathlive";

interface TypedLinesProps {
	readonly lines: readonly Line[];
	readonly onChange: (lines: readonly Line[]) => void;
	/** Makes a new empty line with a fresh key. */
	readonly newLine: () => Line;
	readonly readOnly: boolean;
}

// MathLive is large and only runs in a browser, so it loads when a pad first opens.
const MathLine = lazy(() => import("./MathLine.tsx"));

export interface Line {
	readonly key: number;
	readonly latex: string;
}

/** Numbered formula lines: Enter starts the next one, Backspace on an empty one removes it, arrows move between them. */
export function TypedLines({
	lines,
	onChange,
	newLine,
	readOnly,
}: TypedLinesProps) {
	const fields = useRef(new Map<number, MathfieldElement>());
	const [focus, setFocus] = useState<{ key: number; at: "start" | "end" }>();

	useEffect(() => {
		// Waits until the line is there; a new line often arrives a render after the focus move.
		if (!(focus && lines.some((line) => line.key === focus.key))) {
			return;
		}
		// Just after: the move often starts inside MathLive's own key handling, which keeps focus where it was.
		const timer = setTimeout(() => {
			const field = fields.current.get(focus.key);
			if (!field) {
				return;
			}
			field.focus();
			field.position = focus.at === "start" ? 0 : field.lastOffset;
			setFocus(undefined);
		});
		return () => clearTimeout(timer);
	}, [focus, lines]);

	const insertAfter = (index: number) => {
		const added = newLine();
		onChange([...lines.slice(0, index + 1), added, ...lines.slice(index + 1)]);
		setFocus({ key: added.key, at: "start" });
	};
	const remove = (index: number) => {
		// The line before takes the focus, or the next one when the first goes; a last line stays.
		const neighbour = lines[index === 0 ? 1 : index - 1];
		if (!neighbour) {
			return;
		}
		onChange(lines.filter((_, i) => i !== index));
		setFocus({ key: neighbour.key, at: "end" });
	};
	const leave = (index: number, direction: "up" | "down") => {
		const target = lines[direction === "up" ? index - 1 : index + 1];
		if (target) {
			setFocus({ key: target.key, at: direction === "up" ? "end" : "start" });
		}
	};

	return (
		<>
			<Suspense fallback={<p className="pad-status">Opening the pad…</p>}>
				<ol className="pad-lines">
					{lines.map((l, index) => (
						<li key={l.key} className="pad-line">
							<MathLine
								value={l.latex}
								label={`Line ${index + 1}`}
								readOnly={readOnly}
								onChange={(latex) =>
									onChange(
										lines.map((other) =>
											other.key === l.key ? { ...other, latex } : other,
										),
									)
								}
								onEnter={() => insertAfter(index)}
								onRemove={() => remove(index)}
								onLeave={(direction) => leave(index, direction)}
								fieldRef={(field) =>
									field
										? fields.current.set(l.key, field)
										: fields.current.delete(l.key)
								}
							/>
						</li>
					))}
				</ol>
			</Suspense>
			{!readOnly && (
				<button
					type="button"
					className="pad-add"
					onClick={() => insertAfter(lines.length - 1)}
				>
					<svg viewBox="0 0 12 12" aria-hidden={true}>
						<path d="M6 2v8M2 6h8" />
					</svg>
					New line
				</button>
			)}
		</>
	);
}
