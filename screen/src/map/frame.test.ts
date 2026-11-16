import { describe, expect, test } from "bun:test";
import { frame, levelAt, panBy, readableScale, scaleOf, zoomAt } from "./frame.ts";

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

  test("a readable view never runs past the world's edge", () => {
    const view = frame(world, size, world, { x: 1900, y: 900, w: 100, h: 100 });
    expect(view).toEqual({ x: 1000, y: 500, w: 1000, h: 500 });
  });

  test("zooming out stops once the whole world shows", () => {
    const start = frame(world, size, world);
    const out = zoomAt(start, 0.01, { x: 1000, y: 500 }, size, world);
    expect(out.w).toBe(2000);
  });

  test("zooming keeps the point under the pointer in place", () => {
    const start = { x: 500, y: 250, w: 1000, h: 500 };
    const point = { x: 750, y: 375 };
    const before = (point.x - start.x) / start.w;
    const zoomed = zoomAt(start, 1.5, point, size, world);
    expect((point.x - zoomed.x) / zoomed.w).toBeCloseTo(before);
  });

  test("panning stops at the world's edge", () => {
    const view = panBy({ x: 500, y: 250, w: 1000, h: 500 }, 5000, -5000, size, world);
    expect(view).toEqual({ x: 1000, y: 0, w: 1000, h: 500 });
  });

  test("zooming out shows ideas while their names read, then regions, then islands", () => {
    expect(levelAt(readableScale)).toBe("ideas");
    expect(levelAt(readableScale * 0.85)).toBe("ideas");
    expect(levelAt(readableScale * 0.6)).toBe("regions");
    expect(levelAt(readableScale * 0.12)).toBe("islands");
  });
});
