import { pageWidth } from "./ink.ts";

/**
 * Where the page is looked at: the page point at the view's top left corner, and how far it is
 * zoomed in. At zoom 1 the page's width fills the view.
 */
export interface Camera {
	readonly x: number;
	readonly y: number;
	readonly zoom: number;
}

export interface View {
	readonly width: number;
	readonly height: number;
}

export const minZoom = 1;
export const maxZoom = 4;

export const startCamera: Camera = { x: 0, y: 0, zoom: 1 };

/** Screen pixels per page unit. */
export const unit = (camera: Camera, view: View) =>
	(view.width / pageWidth) * camera.zoom;

/** The page point under a point in the view. */
export function toPage(
	camera: Camera,
	view: View,
	sx: number,
	sy: number,
): [number, number] {
	const u = unit(camera, view);
	return [camera.x + sx / u, camera.y + sy / u];
}

/** The camera kept on the page: zoom within bounds, no looking past its sides, its top, or `pageHeight` units down. */
export function clamp(camera: Camera, view: View, pageHeight: number): Camera {
	if (view.width === 0) {
		return camera;
	}
	const zoom = Math.min(maxZoom, Math.max(minZoom, camera.zoom));
	const u = unit({ ...camera, zoom }, view);
	const x = Math.min(pageWidth - view.width / u, Math.max(0, camera.x));
	const y = Math.min(
		Math.max(0, pageHeight - view.height / u),
		Math.max(0, camera.y),
	);
	return { x, y, zoom };
}

/** Zoomed to `zoom`, keeping the page point under (sx, sy) in place, as a pinch does. */
export function zoomAround(
	camera: Camera,
	view: View,
	zoom: number,
	sx: number,
	sy: number,
): Camera {
	const [px, py] = toPage(camera, view, sx, sy);
	const u = unit({ ...camera, zoom }, view);
	return { x: px - sx / u, y: py - sy / u, zoom };
}

/** Moved so the page follows a finger that moved (dx, dy) pixels. */
export function panBy(
	camera: Camera,
	view: View,
	dx: number,
	dy: number,
): Camera {
	const u = unit(camera, view);
	return { ...camera, x: camera.x - dx / u, y: camera.y - dy / u };
}
