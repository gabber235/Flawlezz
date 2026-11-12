import { describe, expect, test } from "bun:test";
import { clamp, panBy, startCamera, toPage, zoomAround } from "./ink-camera.ts";
import { bounds, compact, erase, lassoed, moved, paintOrder, pieces, sameDrawing, scribbledOut, straightened, strokePath, type Stroke } from "./ink.ts";

/** A stroke through the given x, y points, at even pressure. */
const through = (...at: number[][]): number[] => at.flatMap(([x, y]) => [x!, y!, 0.5]);
const ink = (...at: number[][]): Stroke => ({ pen: "ink", points: through(...at) });

const line = ink([100, 100], [150, 100], [200, 100]);
const other = ink([100, 300], [200, 300]);

/** Back and forth across a box, `passes` times, in small steps like a pen reports. */
function zigzag(left: number, right: number, top: number, bottom: number, passes: number): number[] {
  const at: number[][] = [];
  for (let i = 0; i <= passes; i++) {
    const x = i % 2 === 0 ? left : right;
    const y = top + ((bottom - top) * i) / passes;
    const [px, py] = at.at(-1) ?? [x, y];
    for (let s = 1; s <= 8; s++) at.push([px! + ((x - px!) * s) / 8, py! + ((y - py!) * s) / 8]);
  }
  return through(...at);
}

/** A circle drawn in small steps. */
const circle = (cx: number, cy: number, r: number) => through(...Array.from({ length: 60 }, (_, i) => [cx + r * Math.cos((i / 59) * 2 * Math.PI), cy + r * Math.sin((i / 59) * 2 * Math.PI)]));

describe("ink", () => {
  test("a stroke becomes a closed outline, and a tap still leaves a mark", () => {
    expect(strokePath(line.points, "ink")).toMatch(/^M[\d. ]+Q[\d. ]+Z$/);
    expect(strokePath([100, 100, 0.5], "ink")).not.toBe("");
  });

  test("the eraser takes whole strokes it touches, also between reported points, and leaves the rest", () => {
    expect(erase([line, other], 175, 105)).toEqual([other]);
    expect(erase([line, other], 150, 200)).toEqual([line, other]);
    expect(erase([ink([0, 0], [400, 0])], 200, 5)).toEqual([]);
  });

  test("bounds wrap all ink with its width and a margin, and there are none without ink", () => {
    expect(bounds([line, other], 10)).toEqual({ x: 87.5, y: 87.5, width: 125, height: 225 });
    expect(bounds([])).toBeUndefined();
  });

  test("compacting rounds positions to units and pressure to two decimals", () => {
    expect(compact([10.4, 20.6, 0.4567])).toEqual([10, 21, 0.46]);
  });

  test("drawings are the same only when every pen and point is", () => {
    expect(sameDrawing([line], [{ pen: "ink", points: [...line.points] }])).toBe(true);
    expect(sameDrawing([line], [{ pen: "accent", points: line.points }])).toBe(false);
    expect(sameDrawing([line], [other])).toBe(false);
    expect(sameDrawing([line], [])).toBe(false);
  });

  test("a stroke too long for a send is cut into pieces that join where they meet", () => {
    const long = ink(...Array.from({ length: 7 }, (_, i) => [i, 0]));
    const cut = pieces(long, 3);
    expect(cut.map((s) => s.points.filter((_, i) => i % 3 === 0))).toEqual([[0, 1, 2], [2, 3, 4], [4, 5, 6]]);
    expect(pieces(line, 3)).toEqual([line]);
  });

  test("the marker is painted first, so it lies under the ink", () => {
    const marker: Stroke = { pen: "marker", points: line.points };
    expect(paintOrder([line, marker, other])).toEqual([marker, line, other]);
  });
});

describe("scribbling out", () => {
  const word = [ink([300, 200], [340, 260]), ink([340, 200], [300, 260]), ink([360, 230], [400, 230])];

  test("a zigzag over ink crosses out the strokes under it", () => {
    expect(scribbledOut([...word, other], zigzag(290, 410, 200, 260, 6))).toEqual(word);
  });

  test("a quick scribble with only a few passes still counts", () => {
    expect(scribbledOut(word, zigzag(290, 410, 215, 245, 4))).toEqual(word);
  });

  test("a zigzag over empty paper stays ink", () => {
    expect(scribbledOut(word, zigzag(600, 720, 200, 260, 6))).toBeUndefined();
  });

  test("letters with sharp turns and round shapes stay ink, even over other ink", () => {
    const w = through([300, 200], [320, 260], [340, 210], [360, 260], [380, 200]);
    expect(scribbledOut(word, w)).toBeUndefined();
    expect(scribbledOut(word, circle(350, 230, 40))).toBeUndefined();
  });

  test("a long stroke a scribble only grazes at its end stays", () => {
    const long = ink([0, 230], [1000, 230]);
    expect(scribbledOut([long, ...word.slice(0, 2)], zigzag(290, 350, 200, 260, 6))).toEqual(word.slice(0, 2));
  });
});

describe("straightening", () => {
  test("a wobbly line becomes straight, from its start to the pen", () => {
    const wobbly = through([100, 100], [150, 104], [200, 112], [250, 130]);
    const straight = straightened(wobbly, 250, 130)!;
    expect(straight.slice(0, 2)).toEqual([100, 100]);
    expect(straight.slice(-3, -1)).toEqual([250, 130]);
  });

  test("a nearly level line snaps level, and a nearly upright one upright", () => {
    expect(straightened(through([100, 100], [300, 108]), 300, 108)!.slice(-3, -1)).toEqual([300, 100]);
    expect(straightened(through([100, 100], [106, 300]), 106, 300)!.slice(-3, -1)).toEqual([100, 300]);
  });

  test("a curve, a hook or a dot is not a line", () => {
    expect(straightened(circle(200, 200, 50).slice(0, 90), 250, 200)).toBeUndefined();
    expect(straightened(through([100, 100], [300, 100], [200, 100]), 200, 100)).toBeUndefined();
    expect(straightened(through([100, 100], [105, 101]), 105, 101)).toBeUndefined();
  });
});

describe("lasso", () => {
  test("it takes the strokes mostly inside its loop", () => {
    const loop = [50, 50, 250, 50, 250, 150, 50, 150];
    expect(lassoed([line, other, ink([200, 100], [400, 100], [500, 100])], loop)).toEqual([0]);
  });

  test("moving a stroke moves every point and keeps the pen", () => {
    expect(moved(line, 10, -20)).toEqual({ pen: "ink", points: through([110, 80], [160, 80], [210, 80]) });
  });
});

describe("camera", () => {
  const view = { width: 500, height: 400 };

  test("the page point under a finger stays there while pinching", () => {
    const zoomed = zoomAround(startCamera, view, 2, 250, 200);
    expect(toPage(zoomed, view, 250, 200)).toEqual(toPage(startCamera, view, 250, 200));
  });

  test("it never looks past the page's sides, its top, or below its writing", () => {
    expect(clamp({ x: -50, y: -50, zoom: 1 }, view, 2000)).toEqual({ x: 0, y: 0, zoom: 1 });
    expect(clamp({ x: 900, y: 5000, zoom: 2 }, view, 2000)).toEqual({ x: 500, y: 1600, zoom: 2 });
    expect(clamp({ x: 0, y: 0, zoom: 9 }, view, 2000).zoom).toBe(4);
  });

  test("panning follows the finger", () => {
    expect(panBy({ x: 100, y: 100, zoom: 2 }, view, 10, -20)).toEqual({ x: 90, y: 120, zoom: 2 });
  });
});
