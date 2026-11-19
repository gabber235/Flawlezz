import { afterEach, beforeEach, describe, expect, jest, test } from "bun:test";
import { act } from "react";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import { useStage } from "./use-stage.ts";

const pass = (ms: number) => act(() => jest.advanceTimersByTime(ms));
const stage = (times: readonly number[]) =>
	renderHook((steps: readonly number[]) => useStage(steps), times);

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
	delete (globalThis as { matchMedia?: unknown }).matchMedia;
});

describe("useStage", () => {
	test("counts the steps whose time has passed", async () => {
		const hook = await stage([100, 300]);
		expect(hook.result()).toBe(0);
		await pass(99);
		expect(hook.result()).toBe(0);
		await pass(1);
		expect(hook.result()).toBe(1);
		await pass(200);
		expect(hook.result()).toBe(2);
	});

	test("with reduced motion every step has passed at once", async () => {
		prefersReducedMotion(true);
		const hook = await stage([100, 300, 900]);
		expect(hook.result()).toBe(3);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("without matchMedia the steps still play", async () => {
		delete (globalThis as { matchMedia?: unknown }).matchMedia;
		const hook = await stage([50]);
		await pass(50);
		expect(hook.result()).toBe(1);
	});

	test("no steps is stage zero", async () => {
		const hook = await stage([]);
		expect(hook.result()).toBe(0);
		expect(jest.getTimerCount()).toBe(0);
	});

	test("an equal but new list does not restart the steps", async () => {
		const hook = await stage([100, 300]);
		await pass(150);
		await hook.rerender([100, 300]);
		expect(hook.result()).toBe(1);
		await pass(150);
		expect(hook.result()).toBe(2);
	});

	test("a different list starts over", async () => {
		const hook = await stage([100]);
		await pass(100);
		expect(hook.result()).toBe(1);
		await hook.rerender([200, 400]);
		expect(hook.result()).toBe(0);
		await pass(200);
		expect(hook.result()).toBe(1);
		await pass(100);
		// The old list's timer is gone, so nothing jumps ahead.
		expect(hook.result()).toBe(1);
	});

	test("unmounting clears its timers", async () => {
		const hook = await stage([100, 300]);
		await hook.unmount();
		expect(jest.getTimerCount()).toBe(0);
	});
});
