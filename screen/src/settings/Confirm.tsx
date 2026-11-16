import { useState } from "react";

/**
 * A button for something that cannot be taken back: the first press asks, in place, and only
 * the second does it. `question` is what the learner is asked; `label` names the action on both buttons.
 */
export function ConfirmButton({
	label,
	question,
	onConfirm,
	aria,
}: {
	label: string;
	question: string;
	onConfirm: () => void;
	aria?: string;
}) {
	const [asking, setAsking] = useState(false);
	if (!asking) {
		return (
			<button
				type="button"
				className="text-button"
				aria-label={aria}
				onClick={() => setAsking(true)}
			>
				{label}
			</button>
		);
	}
	return (
		<span className="settings-confirm" role="group" aria-label={question}>
			<span className="settings-confirm-question">{question}</span>
			<button
				type="button"
				className="text-button"
				onClick={() => setAsking(false)}
				// biome-ignore lint/a11y/noAutofocus: The confirmation replaces the button the learner just pressed, so focus follows to its safe choice.
				autoFocus={true}
			>
				Cancel
			</button>
			<button
				type="button"
				className="text-button settings-danger"
				onClick={() => {
					setAsking(false);
					onConfirm();
				}}
			>
				{label}
			</button>
		</span>
	);
}
