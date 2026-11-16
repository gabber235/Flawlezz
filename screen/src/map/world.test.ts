import { describe, expect, test } from "bun:test";
import { emptyLibrary, regionId, unitId, type Library, type Unit } from "@flawlezz/protocol";
import { layoutWorld, viewOf } from "./world.ts";

const unit = (id: string, region: string, needs: string[] = []): Unit => ({ id: unitId(id), title: id, summary: "", region: regionId(region), needs: needs.map(unitId), from: [] });
const library = (units: Unit[]): Library => ({ ...emptyLibrary, units, regions: [...new Set(units.map((u) => u.region))].map((id) => ({ id, name: id, island: "Maths" })) });

describe("layoutWorld", () => {
  const units = [
    unit("sampling", "Estimation"),
    unit("se", "Estimation", ["sampling"]),
    unit("ci", "Estimation", ["se"]),
    unit("spread", "Estimation", ["sampling"]),
    unit("p", "Testing", ["se"]),
    unit("power", "Testing", ["p"]),
    unit("loops", "Programming"),
  ];

  test("foundations stand left of what builds on them", () => {
    const world = layoutWorld(library(units));
    const x = (id: string) => world.at.get(unitId(id))!.x;
    expect(x("sampling")).toBeLessThan(x("se"));
    expect(x("se")).toBeLessThan(x("ci"));
    expect(x("se")).toBe(x("spread"));
  });

  test("the focus's island is the main one, in the middle; no islands overlap", () => {
    const world = layoutWorld(library(units), unitId("power"));
    const main = world.islands.find((island) => island.main)!;
    expect(main.topic).toBe("Testing");
    expect(main.box.x + main.box.w / 2).toBeCloseTo(0);
    for (const a of world.islands) for (const b of world.islands) {
      if (a === b) continue;
      const apart = a.box.x + a.box.w <= b.box.x || b.box.x + b.box.w <= a.box.x || a.box.y + a.box.h <= b.box.y || b.box.y + b.box.h <= a.box.y;
      expect(apart).toBe(true);
    }
  });

  test("without a focus the biggest island is the main one; links know when they cross islands", () => {
    const world = layoutWorld(library(units));
    expect(world.islands.find((island) => island.main)!.topic).toBe("Estimation");
    const crossing = world.links.filter((link) => link.across).map((link) => [link.from.unit.title, link.to.unit.title]);
    expect(crossing).toEqual([["se", "p"]]);
    expect(world.links).toHaveLength(5);
  });

  test("a cycle in the map does not hang the layout", () => {
    const world = layoutWorld(library([unit("a", "T", ["b"]), unit("b", "T", ["a"])]));
    expect(world.at.size).toBe(2);
  });

  test("a view of one idea is not a close up, and an empty view shows the world", () => {
    const world = layoutWorld(library(units));
    expect(viewOf(world, [unitId("ci")]).w).toBe(660);
    expect(viewOf(world, [])).toEqual(world.bounds);
  });
});
