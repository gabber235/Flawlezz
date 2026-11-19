import { useEffect, useRef, useState } from "react";

/** A send the learner asked for, and whether it waits for the engine. */
export interface SendWhenReady {
	/** Sends now when the engine is reachable, otherwise as soon as it is. */
	readonly ask: () => void;
	readonly waiting: boolean;
}

/**
 * Keeps a send the learner asked for before it could happen: Enter pressed while the screen is
 * still reaching the engine (as it opens, or after the engine was away) goes out once the engine
 * is there, instead of doing nothing. `send` is the latest one given, so it sends what the
 * learner has typed by then.
 */
export function useSendWhenReady(
	ready: boolean,
	send: () => void,
): SendWhenReady {
	const [waiting, setWaiting] = useState(false);
	const latest = useRef(send);
	useEffect(() => {
		latest.current = send;
	});
	useEffect(() => {
		if (waiting && ready) {
			setWaiting(false);
			latest.current();
		}
	}, [waiting, ready]);
	return {
		waiting,
		ask: () => {
			if (ready) {
				latest.current();
			} else {
				setWaiting(true);
			}
		},
	};
}
