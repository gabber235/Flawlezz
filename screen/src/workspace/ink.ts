import { getStroke, type StrokeOptions } from "perfect-freehand";
import {
	inkLimits,
	type Drawing,
	type InkPen,
	type InkStroke,
} from "@flawlezz/protocol";

const looks: Record<Pen, StrokeOptions & { readonly size: number }> = {
	ink: {
		size: 5,
		thinning: 0.55,
		smoothing: 0.5,
		streamline: 0.45,
		simulatePressure: false,
	},
	accent: {
		size: 5,
		thinning: 0.55,
		smoothing: 0.5,
		streamline: 0.45,
		simulatePressure: false,
	},
	marker: {
		size: 24,
		thinning: 0,
		smoothing: 0.6,
		streamline: 0.5,
		simulatePressure: false,
	},
};

type Point = readonly [x: number, y: number];

/** Flat x, y, pressure numbers as triples; an unfinished triple at the end is left out. */
function triples(points: readonly number[]): [number, number, number][] {
	const out: [number, number, number][] = [];
	let x = 0;
	let y = 0;
	for (const [i, n] of points.entries()) {
		if (i % 3 === 0) {
			x = n;
		} else if (i % 3 === 1) {
			y = n;
		} else {
			out.push([x, y, n]);
		}
	}
	return out;
}

function positions(points: readonly number[]): Point[] {
	return triples(points).map(([x, y]) => [x, y]);
}

/** Each point of a closed loop with the one after it, the last with the first. */
function around<T>(loop: readonly T[]): [T, T][] {
	const out = segments(loop);
	const first = loop.at(0);
	const last = loop.at(-1);
	if (first !== undefined && last !== undefined) {
		out.push([last, first]);
	}
	return out;
}

const round = (n: number) => Math.round(n * 10) / 10;

function segmentDistance(
	[px, py]: Point,
	[ax, ay]: Point,
	[bx, by]: Point,
): number {
	const dx = bx - ax;
	const dy = by - ay;
	const length = dx * dx + dy * dy;
	const t =
		length === 0
			? 0
			: Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / length));
	return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
}

/** Points along a path, `gap` units apart. */
function resample(at: readonly Point[], gap: number): Point[] {
	const [start, ...rest] = at;
	if (!start) {
		return [];
	}
	const out: Point[] = [start];
	let [px, py] = start;
	let left = gap;
	for (const [x, y] of rest) {
		let step = Math.hypot(x - px, y - py);
		while (step >= left) {
			const t = left / step;
			px += (x - px) * t;
			py += (y - py) * t;
			out.push([px, py]);
			step -= left;
			left = gap;
		}
		left -= step;
		[px, py] = [x, y];
	}
	return out;
}

function pathLength(at: readonly Point[]): number {
	return segments(at).reduce(
		(length, [a, b]) => length + Math.hypot(b[0] - a[0], b[1] - a[1]),
		0,
	);
}

/** How many times a path doubles back on itself; gentle curves do not count, so a circle has none. */
function reversals(at: readonly Point[]): number {
	let count = 0;
	let heading: Point | undefined;
	for (const [a, b] of segments(at)) {
		const dx = b[0] - a[0];
		const dy = b[1] - a[1];
		const length = Math.hypot(dx, dy);
		if (length === 0) {
			continue;
		}
		const step: Point = [dx / length, dy / length];
		if (!heading) {
			heading = step;
		} else if (step[0] * heading[0] + step[1] * heading[1] < -0.3) {
			count++;
			heading = step;
		} else {
			const hx = heading[0] + step[0];
			const hy = heading[1] + step[1];
			const h = Math.hypot(hx, hy);
			heading = [hx / h, hy / h];
		}
	}
	return count;
}

/** How close to level or upright a straight line must be, in degrees, to snap to it. */
const levelSnap = 5;

function inside([x, y]: Point, polygon: readonly Point[]): boolean {
	let hit = false;
	for (const [[xj, yj], [xi, yi]] of around(polygon)) {
		if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) {
			hit = !hit;
		}
	}
	return hit;
}

/** The longest side of the picture the tutor gets, in pixels. */
const pictureSide = 1400;

/** The colours the tutor's picture uses: it is always dark ink on white paper. */
const paperColors: Record<Pen, string> = {
	ink: "#1f1d33",
	accent: "#4b4be0",
	marker: "rgba(255, 197, 61, 0.55)",
};

/** A stroke as the protocol keeps it: x, y and pressure triples on a page `pageWidth` units wide, in a pen. */
export type Stroke = InkStroke;

export type Pen = InkPen;

export const pageWidth = 1000;

/** The gap between the page's rules, in page units. */
export const ruleGap = 64;

/** How far, in page units, the eraser reaches from the pointer. */
export const eraserReach = 14;

/** How wide a pen's line is, in page units. */
export const penSize = (pen: Pen) => looks[pen].size;

/** The outline of a stroke as an SVG path, in page units; a single tap draws a dot. `done` is false while it is being drawn. */
export function strokePath(
	points: readonly number[],
	pen: Pen,
	done = true,
): string {
	const outline = getStroke(triples(points), { ...looks[pen], last: done });
	const ring = outline.flatMap(([x, y]): Point[] =>
		x === undefined || y === undefined ? [] : [[x, y]],
	);
	const [first] = ring;
	if (!first || ring.length < 2) {
		return "";
	}
	let path = `M${round(first[0])} ${round(first[1])}Q`;
	for (const [[x0, y0], [x1, y1]] of around(ring)) {
		path += `${round(x0)} ${round(y0)} ${round((x0 + x1) / 2)} ${round((y0 + y1) / 2)} `;
	}
	return `${path}Z`;
}

/** Markers first, so the see through marker lies under the ink, as on paper. */
export function paintOrder(strokes: readonly Stroke[]): Stroke[] {
	return [
		...strokes.filter((s) => s.pen === "marker"),
		...strokes.filter((s) => s.pen !== "marker"),
	];
}

/** Whether the stroke passes within `reach` of (x, y), counting the width of its pen. */
export function touches(
	stroke: Stroke,
	x: number,
	y: number,
	reach: number,
): boolean {
	const at = positions(stroke.points);
	const near = reach + penSize(stroke.pen) / 2;
	const [only, ...rest] = at;
	if (only && rest.length === 0) {
		return Math.hypot(only[0] - x, only[1] - y) <= near;
	}
	return segments(at).some(([a, b]) => segmentDistance([x, y], a, b) <= near);
}

/** The strokes left after the eraser passed through (x, y): any stroke it touches goes as a whole. */
export function erase(
	strokes: readonly Stroke[],
	x: number,
	y: number,
	reach = eraserReach,
): Stroke[] {
	return strokes.filter((stroke) => !touches(stroke, x, y, reach));
}

export interface Box {
	readonly x: number;
	readonly y: number;
	readonly width: number;
	readonly height: number;
}

/** The box around every stroke, with `margin` page units around it, or undefined when there is no ink. */
export function bounds(
	strokes: readonly Stroke[],
	margin = 0,
): Box | undefined {
	let left = Number.POSITIVE_INFINITY;
	let top = Number.POSITIVE_INFINITY;
	let right = Number.NEGATIVE_INFINITY;
	let bottom = Number.NEGATIVE_INFINITY;
	for (const stroke of strokes) {
		const half = penSize(stroke.pen) / 2;
		for (const [x, y] of positions(stroke.points)) {
			left = Math.min(left, x - half);
			top = Math.min(top, y - half);
			right = Math.max(right, x + half);
			bottom = Math.max(bottom, y + half);
		}
	}
	if (left === Number.POSITIVE_INFINITY) {
		return undefined;
	}
	return {
		x: left - margin,
		y: top - margin,
		width: right - left + 2 * margin,
		height: bottom - top + 2 * margin,
	};
}

/** Rounds points to keep a drawing small on the wire: positions to whole units, pressure to two decimals. */
export function compact(points: readonly number[]): number[] {
	return points.map((n, i) =>
		i % 3 === 2 ? Math.round(n * 100) / 100 : Math.round(n),
	);
}

/**
 * A stroke a send can carry: one with more points than `most` keeps evenly spaced ones and its
 * last, so a long stroke stays one stroke. Only many seconds of unbroken writing get that long.
 */
export function thinned(
	stroke: Stroke,
	most: number = inkLimits.points,
): Stroke {
	const count = stroke.points.length / 3;
	if (count <= most) {
		return stroke;
	}
	const step = (count - 1) / (most - 1);
	const points: number[] = [];
	for (let i = 0; i < most; i++) {
		const at = Math.round(i * step) * 3;
		points.push(...stroke.points.slice(at, at + 3));
	}
	return { pen: stroke.pen, points };
}

/**
 * The strokes a scribble crosses out, or undefined when `points` is not a scribble: a stroke that
 * zigzags back and forth over ink, as when crossing something out on paper. A zigzag over empty
 * paper, or a letter with a few sharp turns, stays ink.
 */
export function scribbledOut(
	strokes: readonly Stroke[],
	points: readonly number[],
): Stroke[] | undefined {
	const path = resample(positions(points), 6);
	if (path.length < 8 || reversals(path) < 3) {
		return undefined;
	}
	const box = bounds([{ pen: "ink", points }]);
	if (!box) {
		return undefined;
	}
	if (pathLength(path) < 3.5 * Math.hypot(box.width, box.height)) {
		return undefined;
	}
	const crossed = strokes.filter((stroke) => {
		const b = bounds([stroke]);
		if (!b) {
			return false;
		}
		const cx = b.x + b.width / 2;
		const cy = b.y + b.height / 2;
		const centred =
			cx >= box.x - 20 &&
			cx <= box.x + box.width + 20 &&
			cy >= box.y - 20 &&
			cy <= box.y + box.height + 20;
		return centred && path.some(([x, y]) => touches(stroke, x, y, 6));
	});
	return crossed.length > 0 ? crossed : undefined;
}

/**
 * The stroke as a straight line, when it is close to one: from where it started to (toX, toY),
 * snapped level or upright when nearly so. Undefined when the stroke wanders too far from a line.
 */
export function straightened(
	points: readonly number[],
	toX: number,
	toY: number,
	check = true,
): number[] | undefined {
	const at = positions(points);
	const [start] = at;
	if (!start || at.length < 2) {
		return undefined;
	}
	const [sx, sy] = start;
	const chord = Math.hypot(toX - sx, toY - sy);
	if (check) {
		if (chord < 24) {
			return undefined;
		}
		if (pathLength(at) > 1.3 * chord) {
			return undefined;
		}
		const off = Math.max(
			...at.map((p) => segmentDistance(p, [sx, sy], [toX, toY])),
		);
		if (off > Math.max(5, 0.12 * chord)) {
			return undefined;
		}
	}
	const angle = (Math.atan2(toY - sy, toX - sx) * 180) / Math.PI;
	const level = Math.abs(((angle + 360) % 180) - 90);
	let [ex, ey] = [toX, toY];
	if (level > 90 - levelSnap) {
		ey = sy;
	} else if (level < levelSnap) {
		ex = sx;
	}
	const pressure =
		triples(points).reduce((sum, p) => sum + p[2], 0) / at.length;
	const steps = Math.max(1, Math.ceil(Math.hypot(ex - sx, ey - sy) / 8));
	const out: number[] = [];
	for (let i = 0; i <= steps; i++) {
		out.push(
			sx + ((ex - sx) * i) / steps,
			sy + ((ey - sy) * i) / steps,
			pressure,
		);
	}
	return out;
}

/** The positions of the strokes a lasso loop (flat x, y pairs) closes around: at least half of each stroke inside. */
export function lassoed(
	strokes: readonly Stroke[],
	loop: readonly number[],
): number[] {
	const polygon = pairs(loop);
	if (polygon.length < 3) {
		return [];
	}
	return strokes.flatMap((stroke, index) => {
		const at = positions(stroke.points);
		return at.filter((p) => inside(p, polygon)).length * 2 >= at.length
			? [index]
			: [];
	});
}

/** The stroke moved by (dx, dy). */
export function moved(stroke: Stroke, dx: number, dy: number): Stroke {
	return {
		pen: stroke.pen,
		points: compact(
			triples(stroke.points).flatMap(([x, y, pressure]) => [
				x + dx,
				y + dy,
				pressure,
			]),
		),
	};
}

/**
 * A pressure for a finger or a mouse, which have none: fast lines come out thinner, as a pen
 * does on paper. `speed` is in page units per millisecond.
 */
export const speedPressure = (speed: number) =>
	Math.max(0.25, Math.min(0.7, 0.7 - speed * 0.12));

/**
 * The handwriting as the tutor sees it: dark ink on white, cropped to the ink, as base64 PNG.
 * Runs in a browser only.
 */
export async function drawingPng(drawing: Drawing): Promise<string> {
	const box = bounds(drawing.strokes, 30);
	if (!box) {
		throw new Error("a drawing without ink has no picture");
	}
	const scale = Math.min(2, pictureSide / Math.max(box.width, box.height));
	const canvas = document.createElement("canvas");
	canvas.width = Math.ceil(box.width * scale);
	canvas.height = Math.ceil(box.height * scale);
	const context = canvas.getContext("2d");
	if (!context) {
		throw new Error("the drawing could not get a canvas to draw on");
	}
	context.fillStyle = "#ffffff";
	context.fillRect(0, 0, canvas.width, canvas.height);
	context.setTransform(scale, 0, 0, scale, -box.x * scale, -box.y * scale);
	for (const stroke of paintOrder(drawing.strokes)) {
		context.fillStyle = paperColors[stroke.pen];
		context.fill(new Path2D(strokePath(stroke.points, stroke.pen)));
	}
	const blob = await new Promise<Blob>((resolve, reject) =>
		canvas.toBlob(
			(b) =>
				b
					? resolve(b)
					: reject(new Error("the drawing could not be made into a picture")),
			"image/png",
		),
	);
	const bytes = new Uint8Array(await blob.arrayBuffer());
	let binary = "";
	for (let i = 0; i < bytes.length; i += 0x80_00) {
		binary += String.fromCharCode(...bytes.subarray(i, i + 0x80_00));
	}
	return btoa(binary);
}

/** Flat x, y numbers as points; an unpaired x at the end is left out. */
export function pairs(values: readonly number[]): Point[] {
	const out: Point[] = [];
	let x = 0;
	for (const [i, n] of values.entries()) {
		if (i % 2 === 0) {
			x = n;
		} else {
			out.push([x, n]);
		}
	}
	return out;
}

/** Each point of a path with the one after it. */
export function segments<T>(path: readonly T[]): [T, T][] {
	const out: [T, T][] = [];
	let previous: T | undefined;
	for (const point of path) {
		if (previous !== undefined) {
			out.push([previous, point]);
		}
		previous = point;
	}
	return out;
}
