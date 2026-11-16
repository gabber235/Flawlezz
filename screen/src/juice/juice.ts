import { useEffect, useRef, useSyncExternalStore } from "react";

interface JuiceDeps {
	readonly now: () => number;
	readonly play: (sound: JuiceSound) => void;
	readonly buzz: (size: JuiceSize) => void;
	/** Where the settings are kept on this device; absent or failing storage keeps the defaults. */
	readonly storage?: Pick<Storage, "getItem" | "setItem"> | undefined;
}

const sizes: readonly JuiceSize[] = ["small", "medium", "big"];

const defaults: JuiceSettings = { juice: "full", sound: true };

const settingsKey = "flawlezz.juice";

function readSettings(storage: JuiceDeps["storage"]): JuiceSettings {
	try {
		const saved = JSON.parse(
			storage?.getItem(settingsKey) ?? "null",
		) as Partial<JuiceSettings> | null;
		return {
			juice: saved?.juice === "quiet" ? "quiet" : "full",
			sound: saved?.sound !== false,
		};
	} catch {
		return defaults;
	}
}

// The sounds are drawn with Web Audio: a few soft notes, no files to ship.
let audio: AudioContext | undefined;

/** A pentatonic run upwards, so ideas lighting one by one climb and never clash. */
const run = [523.25, 587.33, 659.25, 783.99, 880, 1046.5, 1174.66, 1318.51];

function note(
	context: AudioContext,
	frequency: number,
	at: number,
	length: number,
	volume: number,
	type: OscillatorType = "sine",
) {
	const oscillator = context.createOscillator();
	const gain = context.createGain();
	oscillator.type = type;
	oscillator.frequency.setValueAtTime(frequency, at);
	gain.gain.setValueAtTime(0, at);
	gain.gain.linearRampToValueAtTime(volume, at + 0.008);
	gain.gain.exponentialRampToValueAtTime(0.0001, at + length);
	oscillator.connect(gain).connect(context.destination);
	oscillator.start(at);
	oscillator.stop(at + length + 0.02);
}

function playSound({ size, step }: JuiceSound) {
	try {
		audio ??= new AudioContext();
		if (audio.state === "suspended") {
			audio.resume();
		}
		const at = audio.currentTime + 0.01;
		if (step !== undefined) {
			// Steps past the top of the run repeat its last note; a step before the run has none.
			const pitch = run[Math.min(step, run.length - 1)];
			if (pitch !== undefined) {
				note(
					audio,
					pitch,
					at,
					size === "small" ? 0.18 : 0.35,
					size === "small" ? 0.05 : 0.09,
					"triangle",
				);
			}
			return;
		}
		switch (size) {
			case "small":
				note(audio, 1320, at, 0.06, 0.035);
				return;
			case "medium":
				note(audio, 659.25, at, 0.3, 0.09, "triangle");
				note(audio, 987.77, at + 0.09, 0.45, 0.08, "triangle");
				return;
			case "big":
				for (const [index, frequency] of [
					523.25, 659.25, 783.99, 1046.5,
				].entries()) {
					note(
						audio,
						frequency,
						at + index * 0.08,
						0.9 - index * 0.1,
						0.08,
						"triangle",
					);
				}
				note(audio, 2093, at + 0.32, 0.6, 0.025);
				return;
		}
	} catch {
		// No audio on this device: the moment still shows.
	}
}

const buzzes: Readonly<Record<JuiceSize, number | number[]>> = {
	small: 8,
	medium: [14, 40, 22],
	big: [20, 60, 30, 60, 50],
};

function storageOrNothing(): Storage | undefined {
	try {
		return localStorage;
	} catch {
		return undefined;
	}
}

/**
 * Juice comes in three sizes: big at the end of a lesson, medium for an earned skip or a
 * spot-on answer, small for every button and sum. Each size has a sound to match. A sound
 * never plays while the learner talks (it could land in the transcript and break their
 * thinking): it waits until they stop, or is skipped when that takes too long.
 */
export type JuiceSize = "small" | "medium" | "big";

export interface JuiceSettings {
	/** Full: every size as designed. Quiet: medium and big shrink to small. */
	readonly juice: "full" | "quiet";
	readonly sound: boolean;
}

/** One sound: its size, and for a run of them (ideas lighting one by one) its place in the run. */
export interface JuiceSound {
	readonly size: JuiceSize;
	readonly step?: number;
}

/** A sound asked for while the learner talked plays once they stop, if they stop within this. */
export const talkWaitMs = 2500;

export type Juice = ReturnType<typeof createJuice>;

/** The juice of one screen: its settings, whether the learner is talking, and what plays. */
export function createJuice(deps: JuiceDeps) {
	let settings = readSettings(deps.storage);
	let talking = false;
	let waiting: { sound: JuiceSound; at: number } | undefined;
	const listeners = new Set<() => void>();

	const sized = (size: JuiceSize): JuiceSize =>
		settings.juice === "quiet" ? "small" : size;
	const play = (sound: JuiceSound) => {
		if (settings.sound) {
			deps.play(sound);
		}
	};

	return {
		settings: () => settings,
		/** Follows the settings, for useSyncExternalStore. */
		subscribe(listener: () => void) {
			listeners.add(listener);
			return () => listeners.delete(listener);
		},
		change(next: Partial<JuiceSettings>) {
			settings = { ...settings, ...next };
			try {
				deps.storage?.setItem(settingsKey, JSON.stringify(settings));
			} catch {
				// Kept for this session only.
			}
			for (const listener of listeners) {
				listener();
			}
		},
		/** The size a moment shows at, after the full or quiet setting. */
		size: sized,
		/** A moment happened: its sound plays (or waits for talking to end) and the phone buzzes. */
		fire(size: JuiceSize, step?: number) {
			const sound = {
				size: sized(size),
				...(step === undefined ? {} : { step }),
			};
			deps.buzz(sound.size);
			if (!talking) {
				return play(sound);
			}
			// While talking only the biggest waiting sound is kept; a run collapses into one.
			if (
				!waiting ||
				sizes.indexOf(sound.size) >= sizes.indexOf(waiting.sound.size)
			) {
				waiting = { sound, at: deps.now() };
			}
		},
		talking(now: boolean) {
			if (talking === now) {
				return;
			}
			talking = now;
			if (now) {
				return;
			}
			const held = waiting;
			waiting = undefined;
			if (held && deps.now() - held.at <= talkWaitMs) {
				play(held.sound);
			}
		},
	};
}

/** This screen's juice. */
export const juice = createJuice({
	now: () => performance.now(),
	play: playSound,
	buzz: (size) => navigator.vibrate?.(buzzes[size]),
	storage: storageOrNothing(),
});

export function useJuiceSettings(): JuiceSettings {
	return useSyncExternalStore(juice.subscribe, juice.settings);
}

/**
 * True once `value` turns true after the component mounted: a verdict arriving live, not
 * one read back from an earlier chat. Juice plays on arrival only.
 */
export function useArrived(value: boolean): boolean {
	const atMount = useRef(value);
	return value && !atMount.current;
}

/** Fires juice once when `when` turns true after mount. */
export function useJuiceOnArrival(when: boolean, size: JuiceSize) {
	const arrived = useArrived(when);
	useEffect(() => {
		if (arrived) {
			juice.fire(size);
		}
	}, [arrived, size]);
	return arrived;
}

/** For things that light one by one: each new one fires `size`, a step higher in the run. */
export function useJuiceRun(count: number, size: JuiceSize) {
	const fired = useRef(count);
	useEffect(() => {
		if (count > fired.current) {
			juice.fire(size, count - 1);
		}
		fired.current = count;
	}, [count, size]);
}

/** Every press button, anywhere, gives the small moment as it is pressed. */
export function listenForPresses(root: Document) {
	root.addEventListener("click", (event) => {
		if (
			event.target instanceof Element &&
			event.target.closest(".press-button")
		) {
			juice.fire("small");
		}
	});
}
