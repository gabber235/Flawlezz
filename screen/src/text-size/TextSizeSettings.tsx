import { useId } from "react";
import { radioKeys } from "../settings/radio.ts";
import { sizeName, textSize, textSizes, useTextSize } from "./text-size.ts";
import "../juice/juice.css";

/** The app's text size, a pill of steps. Kept on this device. */
export function TextSizeSettings() {
	const size = useTextSize();
	const id = useId();
	return (
		<div className="settings-row">
			<div className="settings-row-text">
				<p className="settings-row-title" id={id}>
					Size
				</p>
				<p className="settings-row-note">
					Everything grows together. Shortcut: Cmd + and Cmd −, Cmd 0 for
					normal.
				</p>
			</div>
			<div
				className="juice-choice"
				role="radiogroup"
				aria-labelledby={id}
				onKeyDown={radioKeys}
			>
				{textSizes.map((option) => (
					// biome-ignore lint/a11y/useSemanticElements: a choice drawn as a button, with radioKeys for the arrow keys; a native radio input would change how WebKit focuses and picks it
					<button
						key={option}
						type="button"
						role="radio"
						aria-checked={option === size}
						tabIndex={option === size ? 0 : -1}
						onClick={() => textSize?.set(option)}
					>
						{sizeName(option)}
					</button>
				))}
			</div>
		</div>
	);
}
