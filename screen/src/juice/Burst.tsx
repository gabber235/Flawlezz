import type { CSSProperties } from "react";
import "./juice.css";

const counts = { medium: 10, big: 18 } as const;
const colors = ["var(--mint)", "var(--sun)", "var(--primary)", "var(--coral)"];

/**
 * Sparks thrown out from the middle of its parent, once: the medium and big sizes of juice.
 * Decoration only, hidden from assistive tech; the meaning is always in words beside it.
 */
/** How far out a spark flies, as a share of the reach: three rings, so the burst has depth. */
function ringShare(index: number): number {
	if (index % 3 === 0) {
		return 1;
	}
	return index % 3 === 1 ? 0.78 : 0.6;
}

export function Burst({ size }: { size: "medium" | "big" }) {
	const count = counts[size];
	const reach = size === "big" ? 90 : 46;
	return (
		<span className="burst" data-size={size} aria-hidden={true}>
			{Array.from({ length: count }, (_, index) => {
				// Spread evenly, nudged so it never looks like a clock face.
				const angle = (index / count) * 360 + (index % 2 ? 9 : -6);
				const distance = reach * ringShare(index);
				return (
					<i
						// biome-ignore lint/suspicious/noArrayIndexKey: The sparks are generated, fixed in number for the size, and never reordered; a spark is its place in the ring.
						key={index}
						style={
							{
								"--angle": `${angle}deg`,
								"--distance": `${distance}px`,
								"--color": colors[index % colors.length],
								"--delay": `${(index % 4) * 18}ms`,
							} as CSSProperties
						}
					/>
				);
			})}
		</span>
	);
}
