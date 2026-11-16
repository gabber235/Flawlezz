import { describe, expect, test } from "bun:test";
import { createTextSize, type TextSize } from "./text-size.ts";

function setup(saved?: string) {
	const zooms: TextSize[] = [];
	const store = new Map<string, string>(
		saved ? [["flawlezz.text-size", saved]] : [],
	);
	const size = createTextSize({
		apply: (to) => {
			zooms.push(to);
			return Promise.resolve();
		},
		storage: {
			getItem: (key) => store.get(key) ?? null,
			setItem: (key, value) => {
				store.set(key, value);
			},
		},
	});
	return { size, zooms, store };
}

const press = (
	key: string,
	extra: { altKey?: boolean; metaKey?: boolean } = {},
) => ({ key, metaKey: true, ctrlKey: false, altKey: false, ...extra });

describe("text size", () => {
	test("starts at the kept size and zooms the window to it", () => {
		const { size, zooms } = setup("1.3");
		size.start();
		expect(size.size()).toBe(1.3);
		expect(zooms).toEqual([1.3]);
	});

	test("a kept size that is not one of the steps falls back to normal", () => {
		expect(setup("9").size.size()).toBe(1);
	});

	test("a new size is kept and zoomed to", () => {
		const { size, zooms, store } = setup();
		size.set(1.5);
		expect(zooms).toEqual([1.5]);
		expect(store.get("flawlezz.text-size")).toBe("1.5");
	});

	test("the zoom keys step through the sizes and stop at either end", () => {
		const { size } = setup();
		expect(size.key(press("-"))).toBe(true);
		expect(size.size()).toBe(1);
		for (let i = 0; i < 10; i++) {
			size.key(press("="));
		}
		expect(size.size()).toBe(1.75);
		size.key(press("0"));
		expect(size.size()).toBe(1);
	});

	test("other keys are left alone", () => {
		const { size } = setup();
		expect(size.key(press("=", { metaKey: false }))).toBe(false);
		expect(size.key(press("=", { altKey: true }))).toBe(false);
		expect(size.key(press("k"))).toBe(false);
		expect(size.size()).toBe(1);
	});
});
