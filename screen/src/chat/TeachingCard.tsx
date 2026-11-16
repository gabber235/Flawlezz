import type { Library, TeachingId } from "@flawlezz/protocol";
import "./teaching.css";

interface TeachingCardProps {
	readonly id: TeachingId;
	readonly library: Library;
	/** Says something to the tutor as the learner; missing while sending is not possible. */
	readonly onSay?: ((text: string) => void) | undefined;
}

/** What the two buttons say: the learner answers by talking, and these are the two short answers. */
export const teachingAnswers = {
	yes: "Yes, teach me like that.",
	no: "No, keep teaching me as you do.",
} as const;

/**
 * A change the tutor proposed to its own teaching, drawn live from the library. While it waits
 * it asks; once answered it shrinks to one quiet line saying what came of it.
 */
export function TeachingCard({ id, library, onSay }: TeachingCardProps) {
	const change = library.teaching.find((t) => t.id === id);
	if (!change) {
		return null;
	}
	const { status } = change;

	if (status.kind === "proposed") {
		return (
			<div className="teaching-card">
				<span className="kick">A change to how I teach you</span>
				<strong className="teaching-rule">{change.rule}</strong>
				<p className="teaching-why">{change.why}</p>
				<div className="teaching-actions">
					<button
						className="press-button"
						type="button"
						disabled={!onSay}
						onClick={() => onSay?.(teachingAnswers.yes)}
					>
						Yes, do that
					</button>
					<button
						className="press-button press-quiet"
						type="button"
						disabled={!onSay}
						onClick={() => onSay?.(teachingAnswers.no)}
					>
						No thanks
					</button>
					<span className="teaching-or">or say how to change it</span>
				</div>
			</div>
		);
	}

	const said = {
		adopted: "Now teaching you this way",
		declined: "You said no to",
		undone: "Taken back",
		dropped: "Not answered",
	}[status.kind];
	return (
		<p className="teaching-settled" data-status={status.kind}>
			<span
				className={status.kind === "adopted" ? "reading-check" : "teaching-dot"}
				aria-hidden={true}
			/>
			<span>
				{said}: <strong>{change.rule}</strong>
			</span>
		</p>
	);
}
