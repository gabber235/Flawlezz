import { describe, expect, test } from "bun:test";
import {
	clamp,
	maxZoom,
	minZoom,
	startCamera,
	toPage,
	unit,
	zoomAround,
} from "./ink-camera.ts";

const view = { width: 500, height: 400 };
const pageHeight = 3000;
/** One step of a pinch or a ctrl scroll, as the pad applies it: zoom around the fingers, then keep it on the page. */
const pinch = (
	camera: typeof startCamera,
	zoom: number,
	sx: number,
	sy: number,
) => clamp(zoomAround(camera, view, zoom, sx, sy), view, pageHeight);

describe("ink camera", () => {
	test("at the start the page's width fills the view", () => {
		expect(unit(startCamera, view)).toBe(0.5);
		expect(toPage(startCamera, view, 500, 0)).toEqual([1000, 0]);
	});

	test("pinching further in at the closest zoom leaves the page where it is", () => {
		const close = { x: 100, y: 100, zoom: maxZoom };
		expect(pinch(close, maxZoom * 2, 250, 200)).toEqual(close);
	});

	test("pinching further out at the farthest zoom leaves the page where it is", () => {
		const far = { x: 0, y: 600, zoom: minZoom };
		expect(pinch(far, minZoom / 2, 250, 200)).toEqual(far);
	});

	test("a pinch past the closest zoom stops there, still around the fingers", () => {
		const camera = { x: 100, y: 100, zoom: 2 };
		const zoomed = pinch(camera, 10, 250, 200);
		expect(zoomed.zoom).toBe(maxZoom);
		expect(toPage(zoomed, view, 250, 200)).toEqual(
			toPage(camera, view, 250, 200),
		);
	});

	test("a page shorter than the view stays at its top", () => {
		expect(clamp({ x: 0, y: 300, zoom: 1 }, view, 100)).toEqual({
			x: 0,
			y: 0,
			zoom: 1,
		});
	});

	test("before the view has a size the camera is kept as it is", () => {
		const camera = { x: -5, y: -5, zoom: 9 };
		expect(clamp(camera, { width: 0, height: 0 }, pageHeight)).toBe(camera);
	});
});
