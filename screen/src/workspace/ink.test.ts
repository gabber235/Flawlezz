import { describe, expect, test } from "bun:test";
import { bounds, compact, erase, sameDrawing, strokePath } from "./ink.ts";

const line = [100, 100, 0.5, 150, 100, 0.5, 200, 100, 0.5];
const other = [100, 300, 0.5, 200, 300, 0.5];

describe("ink", () => {
  test("a stroke becomes a closed outline, and a tap still leaves a mark", () => {
    expect(strokePath(line)).toMatch(/^M[\d. ]+Q[\d. ]+Z$/);
    expect(strokePath([100, 100, 0.5])).not.toBe("");
  });

  test("the eraser takes whole strokes it touches, and leaves the rest", () => {
    expect(erase([line, other], 150, 105)).toEqual([other]);
    expect(erase([line, other], 150, 200)).toEqual([line, other]);
  });

  test("bounds wrap all ink with a margin, and there are none without ink", () => {
    expect(bounds([line, other], 10)).toEqual({ x: 90, y: 90, width: 120, height: 220 });
    expect(bounds([])).toBeUndefined();
  });

  test("compacting rounds positions to units and pressure to two decimals", () => {
    expect(compact([10.4, 20.6, 0.4567])).toEqual([10, 21, 0.46]);
  });

  test("drawings are the same only when every point is", () => {
    expect(sameDrawing([line], [[...line]])).toBe(true);
    expect(sameDrawing([line], [other])).toBe(false);
    expect(sameDrawing([line], [])).toBe(false);
  });
});
