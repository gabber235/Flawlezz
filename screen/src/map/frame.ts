import type { Box } from "./world.ts";

/**
 * CSS pixels per map unit at which labels show at their CSS size. A view never frames the map
 * smaller than this on its own; the learner can still zoom out to see it all. CSS pixels follow
 * the app's text size, so a bigger text size frames the map closer.
 */
const readableScale = 1;

/** How far in the learner can zoom, as a multiple of readable. */
const closestScale = readableScale * 2.5;

/** Cards zoom out only while idea names still read; further out, the map turns to tiles. */
const cardsWidest = readableScale * 0.8;

/** Tiles zoom in this far; further in, the map turns to cards again. */
const tilesClosest = readableScale * 1.25;

/** A view of `scale` at the size's aspect, centred on (cx, cy) and kept over the world. */
function viewAt(
	cx: number,
	cy: number,
	scale: number,
	size: Size,
	world: Box,
): Box {
	const w = size.w / scale;
	const h = size.h / scale;
	return {
		x: keep(cx, w, world.x, world.w) - w / 2,
		y: keep(cy, h, world.y, world.h) - h / 2,
		w,
		h,
	};
}

/** A centre kept so the view never leaves the world; a view wider than the world centres on it. */
function keep(
	c: number,
	length: number,
	start: number,
	worldLength: number,
): number {
	if (length >= worldLength) {
		return start + worldLength / 2;
	}
	return Math.min(
		Math.max(c, start + length / 2),
		start + worldLength - length / 2,
	);
}

const centre = (box: Box) => ({ cx: box.x + box.w / 2, cy: box.y + box.h / 2 });

/** How far a layout zooms: cards between readable names and close, tiles out to the whole world. */
function limits(layout: Layout, size: Size, world: Box) {
	if (layout === "cards") {
		return { widest: cardsWidest, closest: closestScale };
	}
	return {
		widest: Math.min(size.w / world.w, size.h / world.h, tilesClosest),
		closest: tilesClosest,
	};
}

/** All of `target`, centred, at the size's aspect, never closer than `closest`. */
// Not `fit`: Biome reads that name as a focused test.
function fitBox(target: Box, size: Size, closest = closestScale): Box {
	const fits = Math.min(size.w / target.w, size.h / target.h, closest);
	const { cx, cy } = centre(target);
	return {
		x: cx - size.w / fits / 2,
		y: cy - size.h / fits / 2,
		w: size.w / fits,
		h: size.h / fits,
	};
}

/** Room kept between something laid over the map and what the camera frames clear of it, in CSS pixels. */
const overGap = 8;

/** Edges of a rectangle on screen, in CSS pixels, as a DOMRect gives them. */
interface Edges {
	readonly left: number;
	readonly top: number;
	readonly right: number;
	readonly bottom: number;
}

/** Something drawn on screen, such as an element. */
interface OnScreen {
	readonly getBoundingClientRect: () => Edges;
}

/** An element drawn on screen, with its width before any transform. */
interface Laid extends OnScreen {
	readonly offsetWidth: number;
}

/** What `frame` shows on the whole drawing area, ignoring anything laid over it. */
function frameOn(target: Box, size: Size, world: Box, around: Box): Box {
	if (Math.min(size.w / target.w, size.h / target.h) >= readableScale) {
		return fitBox(target, size);
	}
	const { cx, cy } = centre(around);
	const scale = Math.min(size.w / around.w, size.h / around.h, readableScale);
	return viewAt(cx, cy, scale, size, world);
}

/** Whether `box`, seen through `view`, reaches into the corner `clear` at the drawing area's top right. */
function covered(box: Box, view: Box, size: Size, clear: Size): boolean {
	const scale = size.w / view.w;
	return (
		(box.x + box.w - view.x) * scale > size.w - clear.w &&
		(box.y - view.y) * scale < clear.h
	);
}

/** The map's drawing area on screen, in CSS pixels. */
export interface Size {
	readonly w: number;
	readonly h: number;
	/** The corner at the top right that something laid over the map covers, such as its zoom buttons. */
	readonly clear?: Size | undefined;
}

export const scaleOf = (view: Box, size: Size) => size.w / view.w;

/** How the map is laid out: a card per region listing its ideas, or one small tile per region. */
export type Layout = "cards" | "tiles";

/** Whether tiles at `scale` are too small for their names to read, so each island shows only its name. */
export const islandsOnly = (layout: Layout, scale: number) =>
	layout === "tiles" && scale < readableScale * 0.6;

/** The layout a zoom by `factor` from `scale` asks for: the other one, once it passes this one's limit. */
export function layoutAfter(
	layout: Layout,
	scale: number,
	factor: number,
	size: Size,
	world: Box,
): Layout {
	const { widest, closest } = limits(layout, size, world);
	if (layout === "cards" && factor < 1 && scale * factor < widest) {
		return "tiles";
	}
	if (layout === "tiles" && factor > 1 && scale * factor > closest) {
		return "cards";
	}
	return layout;
}

/**
 * What the camera shows for `target` on a drawing area of `size`: all of the target when that
 * still reads, else a part of it centred on `around` (the ideas that matter right now). That
 * part is readable when `around` fits at readable size; on a drawing area too small for that,
 * such as a phone's, it zooms out until all of `around` shows, since ideas the tutor points at
 * must all be seen even where their names read small.
 *
 * It frames on the whole drawing area, so what matters sits centred. Only when that would put
 * `around` under the covered corner (`size.clear`) does it frame on the part left of that
 * corner instead, at the scale that part allows; the map still draws under the corner.
 */
export function frame(
	target: Box,
	size: Size,
	world: Box,
	around: Box = target,
): Box {
	const whole = frameOn(target, size, world, around);
	const { clear } = size;
	if (!(clear && clear.w < size.w && covered(around, whole, size, clear))) {
		return whole;
	}
	const left = { w: size.w - clear.w, h: size.h };
	const view = frameOn(target, left, world, around);
	// The same scale, reaching on under the corner.
	return { ...view, w: (view.w * size.w) / left.w };
}

/**
 * The corner at the top right of a map's drawing area that `over` covers, with a gap: the
 * map element is `map`, its drawing area inside the padding its `style` gives. The corner is in
 * the map's own CSS pixels, as its padding and drawing area are: while something around the map
 * scales it, such as the pane it sits in growing into place, the screen's distances are
 * scaled back, so the corner is the same as once the map stands still.
 */
export function cornerUnder(
	map: Laid,
	style: { readonly paddingRight: string; readonly paddingTop: string },
	over: OnScreen,
): Size {
	const area = map.getBoundingClientRect();
	const covering = over.getBoundingClientRect();
	const scale = (area.right - area.left) / map.offsetWidth || 1;
	return {
		w:
			(area.right - covering.left) / scale -
			Number.parseFloat(style.paddingRight) +
			overGap,
		h:
			(covering.bottom - area.top) / scale -
			Number.parseFloat(style.paddingTop) +
			overGap,
	};
}

/** Whether two drawing areas are the same, down to where they start and what covers them. */
export const sameArea = (a: Size | undefined, b: Size) =>
	JSON.stringify(a) === JSON.stringify(b);

/** The tiles' view of the whole world, however small that makes it. */
export const overview = (world: Box, size: Size) =>
	fitBox(world, size, tilesClosest);

/** The view zoomed by `factor` around a map point, within what the layout zooms to. */
export function zoomAt(
	view: Box,
	factor: number,
	point: { x: number; y: number },
	size: Size,
	world: Box,
	layout: Layout,
): Box {
	const scale = scaleOf(view, size);
	const { widest, closest } = limits(layout, size, world);
	const next = Math.min(Math.max(scale * factor, widest), closest);
	// The point under the pointer stays under the pointer.
	const kept = scale / next;
	const cx = point.x + (view.x + view.w / 2 - point.x) * kept;
	const cy = point.y + (view.y + view.h / 2 - point.y) * kept;
	return viewAt(cx, cy, next, size, world);
}

/** The view moved by (dx, dy) map units, kept over the world. */
export function panBy(
	view: Box,
	dx: number,
	dy: number,
	size: Size,
	world: Box,
): Box {
	const { cx, cy } = centre(view);
	return viewAt(cx + dx, cy + dy, scaleOf(view, size), size, world);
}

/**
 * A position in CSS pixels moved to the nearest device pixel. WebKit draws the map a shade
 * differently from one paint to the next when it sits between pixels, and its text is crisper
 * on whole ones.
 */
export function onDevicePixel(value: number, ratio: number): number {
	return Math.round(value * ratio) / ratio;
}

export { readableScale };
