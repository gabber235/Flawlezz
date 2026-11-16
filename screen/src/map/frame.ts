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

/**
 * The level for `scale`: ideas while their names still read, regions while a region's name
 * fits its land, islands beyond that. One level at a time keeps a big map calm.
 */
export function levelAt(scale: number): Level {
  if (scale >= readableScale * 0.55) return "ideas";
  if (scale >= readableScale * 0.2) return "regions";
  return "islands";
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
  const fits = Math.min(size.w / target.w, size.h / target.h);
  if (fits >= readableScale) {
    const { cx, cy } = centre(target);
    return { x: cx - size.w / fits / 2, y: cy - size.h / fits / 2, w: size.w / fits, h: size.h / fits };
  }
  const { cx, cy } = centre(around);
  return viewAt(cx, cy, readableScale, size, world);
}

/** The view zoomed by `factor` around a map point, between the whole world and the closest view. */
export function zoomAt(view: Box, factor: number, point: { x: number; y: number }, size: Size, world: Box): Box {
  const scale = scaleOf(view, size);
  const widest = Math.min(readableScale, size.w / world.w, size.h / world.h);
  const next = Math.min(Math.max(scale * factor, widest), closestScale);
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
