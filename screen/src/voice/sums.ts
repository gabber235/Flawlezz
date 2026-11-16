import type { HeardSum } from "@flawlezz/protocol";

/** A sum on screen while the learner talks. */
export interface ShownSum {
	readonly sum: HeardSum;
	/** Bumped each time the engine corrects it, so the change can play once. */
	readonly version: number;
	/** When it last appeared or changed, in update order; the highest gets attention. */
	readonly touched: number;
	/** No longer in the engine's list: fading out, then dropped. */
	readonly leaving: boolean;
}

/**
 * The sums to show after the engine sent `incoming`. Sums keep their place by id, corrections
 * update in place, new ones join at the end, and ones the engine let go stay to fade out.
 */
export function followSums(
	shown: readonly ShownSum[],
	incoming: readonly HeardSum[],
	tick: number,
): ShownSum[] {
	const next = new Map(incoming.map((sum) => [sum.id, sum]));
	const kept = shown.map((item): ShownSum => {
		const sum = next.get(item.sum.id);
		if (!sum) {
			return item.leaving ? item : { ...item, leaving: true };
		}
		const changed =
			sum.expression !== item.sum.expression ||
			sum.value !== item.sum.value ||
			sum.label !== item.sum.label;
		return changed
			? { sum, version: item.version + 1, touched: tick, leaving: false }
			: { ...item, sum, leaving: false };
	});
	const known = new Set(shown.map((item) => item.sum.id));
	const added = incoming
		.filter((sum) => !known.has(sum.id))
		.map(
			(sum): ShownSum => ({ sum, version: 0, touched: tick, leaving: false }),
		);
	return [...kept, ...added];
}

/** The sum that appeared or changed last and is still there. */
export function newestSum(shown: readonly ShownSum[]): string | undefined {
	let newest: ShownSum | undefined;
	for (const item of shown) {
		if (!item.leaving && (!newest || item.touched >= newest.touched)) {
			newest = item;
		}
	}
	return newest?.sum.id;
}

export interface LatestOnly<T> {
	push: (value: T) => void;
	/** Resolves once everything pushed so far was sent. */
	flush: () => Promise<void>;
}

/**
 * Sends one value at a time and skips values superseded while one was in flight. Each heard
 * text is the whole turn so far, so only the newest matters, and parallel sends could arrive
 * out of order and leave an older text standing.
 */
export function latestOnly<T>(
	send: (value: T) => Promise<unknown>,
): LatestOnly<T> {
	let pending: { value: T } | undefined;
	let running: Promise<void> | undefined;
	async function drain() {
		while (pending) {
			const { value } = pending;
			pending = undefined;
			// biome-ignore lint/performance/noAwaitInLoops: one send at a time is the point, so a newer text never arrives before an older one
			await send(value).catch(() => undefined);
		}
		running = undefined;
	}
	return {
		push(value) {
			pending = { value };
			running ??= drain();
		},
		flush: () => running ?? Promise.resolve(),
	};
}
