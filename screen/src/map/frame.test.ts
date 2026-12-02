import { describe, expect, test } from "bun:test";
import {
	cornerUnder,
	frame,
	islandsOnly,
	layoutAfter,
	onDevicePixel,
	panBy,
	readableScale,
	sameArea,
	scaleOf,
	zoomAt,
} from "./frame.ts";

const world = { x: 0, y: 0, w: 2000, h: 1000 };
const size = { w: 1000, h: 500 };

describe("map frame", () => {
	test("a target that reads when it fits is shown whole", () => {
		const view = frame({ x: 100, y: 100, w: 600, h: 300 }, size, world);
		expect(view).toEqual({ x: 100, y: 100, w: 600, h: 300 });
	});

	test("a target too big to read is shown at readable size around what matters", () => {
		const view = frame(world, size, world, { x: 1400, y: 400, w: 200, h: 200 });
		expect(scaleOf(view, size)).toBe(readableScale);
		expect(view).toEqual({ x: 1000, y: 250, w: 1000, h: 500 });
	});

	test("on a drawing area too small to read what matters, the view zooms out until all of it shows", () => {
		const phone = { w: 300, h: 400 };
		const matters = { x: 800, y: 300, w: 600, h: 200 };
		const view = frame(world, phone, world, matters);
		expect(scaleOf(view, phone)).toBe(0.5);
		expect(view.x).toBeLessThanOrEqual(matters.x);
		expect(view.x + view.w).toBeGreaterThanOrEqual(matters.x + matters.w);
	});

	test("what matters stays centred while it is clear of the zoom buttons' corner", () => {
		const buttons = { ...size, clear: { w: 60, h: 150 } };
		const matters = { x: 1400, y: 400, w: 200, h: 200 };
		expect(frame(world, buttons, world, matters)).toEqual(
			frame(world, size, world, matters),
		);
	});

	test("what matters that would sit under the zoom buttons moves left of them, as big as before", () => {
		const buttons = { ...size, clear: { w: 200, h: 250 } };
		const matters = { x: 1100, y: 300, w: 800, h: 100 };
		const view = frame(world, buttons, world, matters);
		const scale = scaleOf(view, buttons);
		expect(scale).toBe(readableScale);
		expect((matters.x + matters.w - view.x) * scale).toBeLessThanOrEqual(
			buttons.w - buttons.clear.w,
		);
		expect((matters.x - view.x) * scale).toBeGreaterThanOrEqual(0);
	});

	test("the corner the zoom buttons cover reaches from their left and bottom edges, with a gap", () => {
		const on = (left: number, top: number, right: number, bottom: number) => ({
			getBoundingClientRect: () => ({ left, top, right, bottom }),
			offsetWidth: right - left,
		});
		const map = on(0, 100, 400, 900);
		const buttons = on(340, 112, 388, 220);
		const style = { paddingRight: "0px", paddingTop: "0px" };
		expect(cornerUnder(map, style, buttons)).toEqual({ w: 68, h: 128 });
		expect(
			cornerUnder(map, { paddingRight: "20px", paddingTop: "10px" }, buttons),
		).toEqual({ w: 48, h: 118 });
	});

	test("the corner the zoom buttons cover is the same while the pane around the map still grows into place", () => {
		// The pane draws everything at 0.98 of its size, shrunk toward the screen's top left.
		const scaled = (
			left: number,
			top: number,
			right: number,
			bottom: number,
		) => ({
			getBoundingClientRect: () => ({
				left: left * 0.98,
				top: top * 0.98,
				right: right * 0.98,
				bottom: bottom * 0.98,
			}),
			offsetWidth: right - left,
		});
		const style = { paddingRight: "20px", paddingTop: "10px" };
		const corner = cornerUnder(
			scaled(0, 100, 400, 900),
			style,
			scaled(340, 112, 388, 220),
		);
		expect(corner.w).toBeCloseTo(48, 9);
		expect(corner.h).toBeCloseTo(118, 9);
	});

	test("a drawing area is the same only when its size and what covers it are", () => {
		const area = { w: 300, h: 400, clear: { w: 60, h: 120 } };
		expect(sameArea(area, { w: 300, h: 400, clear: { w: 60, h: 120 } })).toBe(
			true,
		);
		expect(sameArea(area, { w: 300, h: 400, clear: { w: 60, h: 90 } })).toBe(
			false,
		);
		expect(sameArea(undefined, area)).toBe(false);
	});

	test("a readable view never runs past the world's edge", () => {
		const view = frame(world, size, world, { x: 1900, y: 900, w: 100, h: 100 });
		expect(view).toEqual({ x: 1000, y: 500, w: 1000, h: 500 });
	});

	test("tiles zoom out until the whole world shows; cards only while names read", () => {
		const start = frame(world, size, world);
		expect(
			zoomAt(start, 0.01, { x: 1000, y: 500 }, size, world, "tiles").w,
		).toBe(2000);
		expect(
			scaleOf(
				zoomAt(start, 0.01, { x: 1000, y: 500 }, size, world, "cards"),
				size,
			),
		).toBe(readableScale * 0.8);
	});

	test("zooming keeps the point under the pointer in place", () => {
		const start = { x: 500, y: 250, w: 1000, h: 500 };
		const point = { x: 750, y: 375 };
		const before = (point.x - start.x) / start.w;
		const zoomed = zoomAt(start, 1.5, point, size, world, "cards");
		expect((point.x - zoomed.x) / zoomed.w).toBeCloseTo(before);
	});

	test("panning stops at the world's edge", () => {
		const view = panBy(
			{ x: 500, y: 250, w: 1000, h: 500 },
			5000,
			-5000,
			size,
			world,
		);
		expect(view).toEqual({ x: 1000, y: 0, w: 1000, h: 500 });
	});

	test("tiles show regions while their names read, then only islands", () => {
		expect(islandsOnly("cards", readableScale * 0.12)).toBe(false);
		expect(islandsOnly("tiles", readableScale * 0.7)).toBe(false);
		expect(islandsOnly("tiles", readableScale * 0.12)).toBe(true);
	});

	test("zooming out of cards past readable names turns to tiles, and zooming into tiles turns back", () => {
		expect(layoutAfter("cards", readableScale, 0.9, size, world)).toBe("cards");
		expect(layoutAfter("cards", readableScale * 0.85, 0.9, size, world)).toBe(
			"tiles",
		);
		expect(layoutAfter("tiles", readableScale * 0.6, 1.2, size, world)).toBe(
			"tiles",
		);
		expect(layoutAfter("tiles", readableScale * 1.2, 1.2, size, world)).toBe(
			"cards",
		);
		expect(layoutAfter("tiles", readableScale * 1.2, 0.9, size, world)).toBe(
			"tiles",
		);
	});
});

describe("the map's position", () => {
	test("lands on a whole device pixel", () => {
		expect(onDevicePixel(107.559446, 1)).toBe(108);
		expect(onDevicePixel(107.559446, 2)).toBe(107.5);
		expect(onDevicePixel(79.29185, 3)).toBeCloseTo(79.333_333, 5);
	});

	test("already on a device pixel, it stays put", () => {
		expect(onDevicePixel(40.5, 2)).toBe(40.5);
		expect(onDevicePixel(-12, 1)).toBe(-12);
	});
});
