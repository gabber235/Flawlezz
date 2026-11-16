import type { HeardSum } from "@flawlezz/protocol";
import type { Recognizer, VoiceEvent, VoiceShell } from "./shell.ts";

/**
 * A scripted spoken turn for developing and recording outside the app. Only `shell.ts` picks
 * it, in development builds. Its sums stand in for the engine's until the engine takes `hear`.
 */
const opening =
	"So for the three boxes, each one is twelve hundred minus eight";
const corrected =
	"So for the three boxes, each one is twelve hundred minus eight hundred and seventy five";
const each: HeardSum = {
	id: "each",
	expression: "1200 − 875",
	value: "325",
	label: "each box",
};
const script: readonly {
	at: number;
	words: string;
	sums?: readonly HeardSum[];
}[] = [
	{ at: 500, words: "So for the three" },
	{ at: 1100, words: "So for the three boxes, each one is" },
	{ at: 1800, words: "So for the three boxes, each one is twelve hundred" },
	{
		at: 2400,
		words: opening,
		sums: [
			{ id: "each", expression: "1200 − 8", value: "1192", label: "each box" },
		],
	},
	{ at: 3300, words: `${opening} hundred and` },
	{ at: 3900, words: corrected, sums: [each] },
	{ at: 4800, words: `${corrected}, so that's` },
	{ at: 5500, words: `${corrected}, so that's three twenty five, times three` },
	{
		at: 6200,
		words: `${corrected}, so that's three twenty five, times three for all of them`,
		sums: [
			each,
			{ id: "all", expression: "325 × 3", value: "975", label: "all three" },
		],
	},
	{
		at: 7200,
		words: `${corrected}, so that's three twenty five, times three for all of them, which is what I pay?`,
	},
];
const talking = 7600;

export function demoVoice(): VoiceShell {
	const listeners = new Set<(event: VoiceEvent) => void>();
	const emit = (event: VoiceEvent) => {
		for (const listener of listeners) {
			listener(event);
		}
	};
	let timers: ReturnType<typeof setTimeout>[] = [];
	let levels: ReturnType<typeof setInterval> | undefined;
	let recognizers: Recognizer[] = [
		{
			id: "apple",
			name: "Apple speech",
			note: "Built into the Mac, nothing to download.",
			available: true,
			ready: true,
			chosen: true,
			languages: "English and Dutch",
		},
		{
			id: "fluid",
			name: "Fluid Speech Pro",
			note: "Runs on this computer, works offline.",
			available: true,
			ready: false,
			downloadMb: 653,
			chosen: false,
			languages: "English, Dutch and 23 more",
		},
		{
			id: "windows",
			name: "Windows speech",
			note: "Only on Windows.",
			available: false,
			ready: false,
			chosen: false,
			languages: "English",
		},
	];

	function quiet() {
		timers.forEach(clearTimeout);
		timers = [];
		clearInterval(levels);
	}

	return {
		recognizers: async () => recognizers,
		choose: (id) => {
			recognizers = recognizers.map((r) => ({ ...r, chosen: r.id === id }));
			return Promise.resolve();
		},
		download: (id) =>
			new Promise((resolve) => {
				const totalMb = recognizers.find((r) => r.id === id)?.downloadMb ?? 100;
				let doneMb = 0;
				const step = setInterval(() => {
					doneMb = Math.min(totalMb, doneMb + totalMb / 30);
					emit({ type: "download", id, doneMb, totalMb });
					if (doneMb < totalMb) {
						return;
					}
					clearInterval(step);
					recognizers = recognizers.map((r) =>
						r.id === id ? { ...r, ready: true } : r,
					);
					resolve();
				}, 100);
			}),
		start() {
			quiet();
			for (const { at, words } of script) {
				timers.push(setTimeout(() => emit({ type: "heard", text: words }), at));
			}
			const begun = Date.now();
			levels = setInterval(() => {
				const t = Date.now() - begun;
				const speaking = t < talking && t > 300;
				emit({
					type: "level",
					level: speaking
						? 0.25 +
							0.55 * Math.abs(Math.sin(t / 140) * Math.sin(t / 370)) +
							Math.random() * 0.15
						: 0.04 + Math.random() * 0.04,
				});
			}, 66);
			return Promise.resolve();
		},
		stop() {
			quiet();
			emit({ type: "stopped" });
			return Promise.resolve();
		},
		listen(onEvent) {
			listeners.add(onEvent);
			return () => {
				listeners.delete(onEvent);
			};
		},
		standIn: {
			listening(words) {
				const at = script.findIndex((step) => step.words === words);
				const sums =
					script.slice(0, at + 1).findLast((step) => step.sums)?.sums ?? [];
				return { words, sums };
			},
		},
	};
}
