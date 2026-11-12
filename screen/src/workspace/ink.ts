import { getStroke } from "perfect-freehand";
import type { Drawing } from "@flawlezz/protocol";

/** A stroke as the protocol keeps it: x, y and pressure triples on a page `pageWidth` units wide. */
export type Stroke = readonly number[];

export const pageWidth = 1000;

/** How far, in page units, the eraser reaches from the pointer. */
export const eraserReach = 14;

const pen = { size: 5, thinning: 0.55, smoothing: 0.5, streamline: 0.45, simulatePressure: false } as const;

function triples(stroke: Stroke): [number, number, number][] {
  const points: [number, number, number][] = [];
  for (let i = 0; i + 2 < stroke.length; i += 3) points.push([stroke[i]!, stroke[i + 1]!, stroke[i + 2]!]);
  return points;
}

/** The outline of a stroke as an SVG path, in page units; a single tap draws a dot. */
export function strokePath(stroke: Stroke, done = true): string {
  const outline = getStroke(triples(stroke), { ...pen, last: done });
  if (outline.length < 2) return "";
  const [first, ...rest] = outline;
  let path = `M${round(first![0])} ${round(first![1])}Q`;
  for (let i = 0; i < outline.length; i++) {
    const [x0, y0] = outline[i]!;
    const [x1, y1] = outline[(i + 1) % outline.length]!;
    path += `${round(x0)} ${round(y0)} ${round((x0 + x1) / 2)} ${round((y0 + y1) / 2)} `;
  }
  return rest.length > 0 ? `${path}Z` : path;
}

const round = (n: number) => Math.round(n * 10) / 10;

/** The strokes left after the eraser passed through (x, y): any stroke it touches goes as a whole. */
export function erase(strokes: readonly Stroke[], x: number, y: number, reach = eraserReach): Stroke[] {
  return strokes.filter((stroke) => !triples(stroke).some(([px, py]) => Math.hypot(px - x, py - y) <= reach));
}

export interface Box {
  readonly x: number;
  readonly y: number;
  readonly width: number;
  readonly height: number;
}

/** The box around every stroke, with `margin` page units around it, or undefined when there is no ink. */
export function bounds(strokes: readonly Stroke[], margin = 0): Box | undefined {
  let left = Infinity;
  let top = Infinity;
  let right = -Infinity;
  let bottom = -Infinity;
  for (const stroke of strokes) {
    for (const [x, y] of triples(stroke)) {
      left = Math.min(left, x);
      top = Math.min(top, y);
      right = Math.max(right, x);
      bottom = Math.max(bottom, y);
    }
  }
  if (left === Infinity) return undefined;
  return { x: left - margin, y: top - margin, width: right - left + 2 * margin, height: bottom - top + 2 * margin };
}

/** Rounds points to keep a drawing small on the wire: positions to whole units, pressure to two decimals. */
export function compact(stroke: readonly number[]): Stroke {
  return stroke.map((n, i) => (i % 3 === 2 ? Math.round(n * 100) / 100 : Math.round(n)));
}

/** The longest side of the picture the tutor gets, in pixels. */
const pictureSide = 1400;

/**
 * The handwriting as the tutor sees it: dark ink on white, cropped to the ink, as base64 PNG.
 * Runs in a browser only.
 */
export async function drawingPng(drawing: Drawing): Promise<string> {
  const box = bounds(drawing.strokes, 30)!;
  const scale = Math.min(2, pictureSide / Math.max(box.width, box.height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.ceil(box.width * scale);
  canvas.height = Math.ceil(box.height * scale);
  const context = canvas.getContext("2d")!;
  context.fillStyle = "#ffffff";
  context.fillRect(0, 0, canvas.width, canvas.height);
  context.setTransform(scale, 0, 0, scale, -box.x * scale, -box.y * scale);
  context.fillStyle = "#1f1d33";
  for (const stroke of drawing.strokes) context.fill(new Path2D(strokePath(stroke)));
  const blob = await new Promise<Blob>((resolve, reject) => canvas.toBlob((b) => (b ? resolve(b) : reject(new Error("the drawing could not be made into a picture"))), "image/png"));
  const bytes = new Uint8Array(await blob.arrayBuffer());
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(binary);
}

/** Whether two drawings have the same strokes. */
export function sameDrawing(a: readonly Stroke[], b: readonly Stroke[]): boolean {
  return a.length === b.length && a.every((stroke, i) => stroke.length === b[i]!.length && stroke.every((n, j) => n === b[i]![j]));
}
