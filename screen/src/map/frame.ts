import type { Box } from "./world.ts";

/** The map's drawing area on screen, in CSS pixels. */
export interface Size {
  readonly w: number;
  readonly h: number;
}

/**
 * CSS pixels per map unit at which labels show at their CSS size. A view never frames the map
 * smaller than this on its own; the learner can still zoom out to see it all. CSS pixels follow
 * the app's text size, so a bigger text size frames the map closer.
 */
export const readableScale = 1;
/** How far in the learner can zoom, as a multiple of readable. */
const closestScale = readableScale * 2.5;

export const scaleOf = (view: Box, size: Size) => size.w / view.w;

/** What the map shows at a zoom: each idea, each region as one place, or each island as one place. */
export type Level = "ideas" | "regions" | "islands";

/** How the map is laid out: a card per region listing its ideas, or one small tile per region. */
export type Layout = "cards" | "tiles";

/** Cards zoom out only while idea names still read; further out, the map turns to tiles. */
const cardsWidest = readableScale * 0.8;
/** Tiles zoom in this far; further in, the map turns to cards again. */
const tilesClosest = readableScale * 1.25;

/**
 * The level for a layout at `scale`: cards show ideas; tiles show regions while their names
 * read, and islands beyond that. One level at a time keeps a big map calm.
 */
export function levelAt(layout: Layout, scale: number): Level {
  if (layout === "cards") return "ideas";
  return scale >= readableScale * 0.6 ? "regions" : "islands";
}

/** How far a layout zooms: cards between readable names and close, tiles out to the whole world. */
function limits(layout: Layout, size: Size, world: Box) {
  if (layout === "cards") return { widest: cardsWidest, closest: closestScale };
  return { widest: Math.min(size.w / world.w, size.h / world.h, tilesClosest), closest: tilesClosest };
}

/** The layout a zoom by `factor` from `scale` asks for: the other one, once it passes this one's limit. */
export function layoutAfter(layout: Layout, scale: number, factor: number, size: Size, world: Box): Layout {
  const { widest, closest } = limits(layout, size, world);
  if (layout === "cards" && factor < 1 && scale * factor < widest) return "tiles";
  if (layout === "tiles" && factor > 1 && scale * factor > closest) return "cards";
  return layout;
}

/** A view of `scale` at the size's aspect, centred on (cx, cy) and kept over the world. */
function viewAt(cx: number, cy: number, scale: number, size: Size, world: Box): Box {
  const w = size.w / scale;
  const h = size.h / scale;
  return { x: keep(cx, w, world.x, world.w) - w / 2, y: keep(cy, h, world.y, world.h) - h / 2, w, h };
}

/** A centre kept so the view never leaves the world; a view wider than the world centres on it. */
function keep(c: number, length: number, start: number, worldLength: number): number {
  if (length >= worldLength) return start + worldLength / 2;
  return Math.min(Math.max(c, start + length / 2), start + worldLength - length / 2);
}

const centre = (box: Box) => ({ cx: box.x + box.w / 2, cy: box.y + box.h / 2 });

/**
 * What the camera shows for `target` on a drawing area of `size`: all of the target when that
 * still reads, else a readable part of it centred on `around` (the ideas that matter right now).
 */
export function frame(target: Box, size: Size, world: Box, around: Box = target): Box {
  if (Math.min(size.w / target.w, size.h / target.h) >= readableScale) return fit(target, size);
  const { cx, cy } = centre(around);
  return viewAt(cx, cy, readableScale, size, world);
}

/** The tiles' view of the whole world, however small that makes it. */
export const overview = (world: Box, size: Size) => fit(world, size, tilesClosest);

/** All of `target`, centred, at the size's aspect, never closer than `closest`. */
function fit(target: Box, size: Size, closest = closestScale): Box {
  const fits = Math.min(size.w / target.w, size.h / target.h, closest);
  const { cx, cy } = centre(target);
  return { x: cx - size.w / fits / 2, y: cy - size.h / fits / 2, w: size.w / fits, h: size.h / fits };
}

/** The view zoomed by `factor` around a map point, within what the layout zooms to. */
export function zoomAt(view: Box, factor: number, point: { x: number; y: number }, size: Size, world: Box, layout: Layout): Box {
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
export function panBy(view: Box, dx: number, dy: number, size: Size, world: Box): Box {
  const { cx, cy } = centre(view);
  return viewAt(cx + dx, cy + dy, scaleOf(view, size), size, world);
}
