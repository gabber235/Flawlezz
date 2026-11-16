import { useEffect, useState } from "react";

/**
 * How many of `times` (milliseconds since mount) have passed: a choreography in steps. With
 * reduced motion every step has passed at once.
 */
export function useStage(times: readonly number[]): number {
	const [stage, setStage] = useState(0);
	// The steps by value, so a new but equal list does not restart them.
	const schedule = times.join(",");
	useEffect(() => {
		const steps = schedule === "" ? [] : schedule.split(",").map(Number);
		const reduced = globalThis.matchMedia?.(
			"(prefers-reduced-motion: reduce)",
		).matches;
		if (reduced) {
			setStage(steps.length);
			return;
		}
		setStage(0);
		const timers = steps.map((time, index) =>
			setTimeout(() => setStage(index + 1), time),
		);
		return () => timers.forEach(clearTimeout);
	}, [schedule]);
	return stage;
}
