/** An on and off switch for one setting. `label` names the setting for screen readers. */
export function Switch({
	on,
	label,
	onChange,
	disabled,
}: {
	on: boolean;
	label: string;
	onChange: (on: boolean) => void;
	disabled?: boolean;
}) {
	return (
		<button
			type="button"
			role="switch"
			className="settings-switch"
			aria-checked={on}
			aria-label={label}
			disabled={disabled}
			onClick={() => onChange(!on)}
		>
			<span className="settings-switch-knob" aria-hidden={true} />
		</button>
	);
}
