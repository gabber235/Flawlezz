import { useId } from "react";
import {
	juice,
	useJuiceSettings,
	type JuiceSettings as Settings,
} from "./juice.ts";
import { radioKeys } from "../settings/radio.ts";
import "./juice.css";

function Choice<T extends string | boolean>({
	label,
	note,
	value,
	options,
	onChange,
}: {
	label: string;
	note: string;
	value: T;
	options: readonly (readonly [T, string])[];
	onChange: (value: T) => void;
}) {
	const id = useId();
	return (
		<div className="settings-row">
			<div className="settings-row-text">
				<p className="settings-row-title" id={id}>
					{label}
				</p>
				<p className="settings-row-note">{note}</p>
			</div>
			<div
				className="juice-choice"
				role="radiogroup"
				aria-labelledby={id}
				onKeyDown={radioKeys}
			>
				{options.map(([option, name]) => (
					// biome-ignore lint/a11y/useSemanticElements: a choice drawn as a button, with radioKeys for the arrow keys; a native radio input would change how WebKit focuses and picks it
					<button
						key={String(option)}
						type="button"
						role="radio"
						aria-checked={option === value}
						tabIndex={option === value ? 0 : -1}
						onClick={() => onChange(option)}
					>
						{name}
					</button>
				))}
			</div>
		</div>
	);
}

/** How celebrations feel: their size and whether they make a sound. Kept per device. */
export function JuiceSettings() {
	const settings = useJuiceSettings();
	return (
		<>
			<Choice<Settings["juice"]>
				label="Size"
				note="Full: confetti and a bounce. Quiet: a small tick."
				value={settings.juice}
				options={[
					["full", "Full"],
					["quiet", "Quiet"],
				]}
				onChange={(value) => juice.change({ juice: value })}
			/>
			<Choice<boolean>
				label="Sound"
				note="A short sound with each celebration."
				value={settings.sound}
				options={[
					[true, "On"],
					[false, "Off"],
				]}
				onChange={(value) => juice.change({ sound: value })}
			/>
		</>
	);
}
