import { afterEach, beforeEach, describe, expect, jest, test } from "bun:test";
import { act } from "react";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import {
	isVisualTrackTransition,
	useVisualPresence,
	visualCloseMs,
} from "./use-visual-presence.ts";

interface Visual {
	readonly id: string;
}

const first: Visual = { id: "first" };
const second: Visual = { id: "second" };

const pass = (ms: number) => act(() => jest.advanceTimersByTime(ms));
const presence = (initial?: Visual) =>
	renderHook<ReturnType<typeof useVisualPresence<Visual>>, Visual | undefined>(
		(shown) => useVisualPresence(shown),
		initial,
	);

function prefersReducedMotion(reduced: boolean) {
	globalThis.matchMedia = ((query: string) => ({
		matches: reduced && query === "(prefers-reduced-motion: reduce)",
	})) as unknown as typeof matchMedia;
}

beforeEach(() => {
	jest.useFakeTimers();
	prefersReducedMotion(false);
});

afterEach(async () => {
	await cleanup();
	jest.useRealTimers();
	(globalThis as { matchMedia?: unknown }).matchMedia = undefined;
});

describe("useVisualPresence", () => {
	test("starts closed with nothing mounted and no timers", async () => {
		const hook = await presence();
		expect(hook.result().rendered).toBeUndefined();
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("keeps a closing visual mounted until its exit finishes", async () => {
		const hook = await presence();
		await hook.rerender(first);
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(false);

		await hook.rerender(undefined);
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(true);
		expect(jest.getTimerCount()).toBe(1);

		await pass(visualCloseMs - 1);
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(true);

		await pass(1);
		expect(hook.result().rendered).toBeUndefined();
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("finishClosing unmounts a closing visual early and clears its fallback timer", async () => {
		const hook = await presence(first);
		await hook.rerender(undefined);
		expect(hook.result().closing).toBe(true);
		expect(jest.getTimerCount()).toBe(1);

		await act(() => hook.result().finishClosing());
		expect(hook.result().rendered).toBeUndefined();
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("finishClosing does nothing while a visual is open", async () => {
		const hook = await presence(first);
		await act(() => hook.result().finishClosing());
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(false);
	});

	test("reopening the same visual mid exit cancels the unmount cleanly", async () => {
		const hook = await presence(first);
		await hook.rerender(undefined);
		await pass(visualCloseMs / 2);
		expect(hook.result().closing).toBe(true);

		await hook.rerender(first);
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);

		// Passing the rest of the original close window leaves the reopened visual mounted.
		await pass(visualCloseMs * 2);
		expect(hook.result().rendered).toBe(first);
		expect(hook.result().closing).toBe(false);
	});

	test("opening another visual mid exit cancels the unmount and swaps to the new visual", async () => {
		const hook = await presence(first);
		await hook.rerender(undefined);
		await pass(visualCloseMs / 2);
		expect(hook.result().closing).toBe(true);

		await hook.rerender(second);
		expect(hook.result().rendered).toBe(second);
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("switching directly between two visuals swaps immediately without closing", async () => {
		const hook = await presence(first);
		await hook.rerender(second);
		expect(hook.result().rendered).toBe(second);
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("with reduced motion closing unmounts immediately with no exit delay", async () => {
		prefersReducedMotion(true);
		const hook = await presence(first);
		expect(hook.result().rendered).toBe(first);

		await hook.rerender(undefined);
		expect(hook.result().rendered).toBeUndefined();
		expect(hook.result().closing).toBe(false);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("unmounting mid exit clears the fallback timer", async () => {
		const hook = await presence(first);
		await hook.rerender(undefined);
		expect(jest.getTimerCount()).toBe(1);

		await hook.unmount();
		expect(jest.getTimerCount()).toBe(0);
	});
});

describe("isVisualTrackTransition", () => {
	test("matches grid track transitions on the conversation container itself", () => {
		const container = {};
		const child = {};
		expect(
			isVisualTrackTransition({
				target: container,
				currentTarget: container,
				propertyName: "grid-template-columns",
			}),
		).toBe(true);
		expect(
			isVisualTrackTransition({
				target: container,
				currentTarget: container,
				propertyName: "grid-template-rows",
			}),
		).toBe(true);
		expect(
			isVisualTrackTransition({
				target: child,
				currentTarget: container,
				propertyName: "grid-template-columns",
			}),
		).toBe(false);
		expect(
			isVisualTrackTransition({
				target: container,
				currentTarget: container,
				propertyName: "opacity",
			}),
		).toBe(false);
	});
});
