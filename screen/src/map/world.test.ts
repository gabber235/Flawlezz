import { describe, expect, test } from "bun:test";
import { emptyLibrary, regionId, unitId, type Library, type Unit } from "@flawlezz/protocol";
import { layoutWorld, storyLinks, viewOf, type Box } from "./world.ts";

const unit = (id: string, region: string, needs: string[] = []): Unit => ({ id: unitId(id), title: id, summary: "", region: regionId(region), needs: needs.map(unitId), from: [] });
const islandOf: Record<string, string> = { Estimation: "Statistics", Testing: "Statistics", Programming: "Computing", T: "T" };
const library = (units: Unit[]): Library => ({ ...emptyLibrary, units, regions: [...new Set(units.map((u) => u.region))].map((id) => ({ id, name: id, island: islandOf[id] ?? id })) });

const inside = (inner: Box, outer: Box) => inner.x >= outer.x && inner.y >= outer.y && inner.x + inner.w <= outer.x + outer.w && inner.y + inner.h <= outer.y + outer.h;
const apart = (a: Box, b: Box) => a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y;
const pairs = <T,>(items: readonly T[]) => items.flatMap((a, i) => items.slice(i + 1).map((b) => [a, b] as const));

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

  test("an island per domain holds its regions, and a region holds its ideas", () => {
    const world = layoutWorld(library(units));
    expect(world.islands.map((island) => [island.name, island.regions.map((r) => r.region.name)])).toEqual([
      ["Statistics", ["Estimation", "Testing"]],
      ["Computing", ["Programming"]],
    ]);
    for (const island of world.islands) {
      for (const region of island.regions) {
        expect(inside(region.box, island.box)).toBe(true);
        for (const placed of region.units) expect(inside({ x: placed.x, y: placed.y, w: 0, h: 0 }, region.box)).toBe(true);
      }
      for (const [a, b] of pairs(island.regions)) expect(apart(a.box, b.box)).toBe(true);
    }
  });

  test("foundations stand left of what builds on them, for ideas and for regions", () => {
    const world = layoutWorld(library(units));
    const x = (id: string) => world.at.get(unitId(id))!.x;
    expect(x("sampling")).toBeLessThan(x("se"));
    expect(x("se")).toBeLessThan(x("ci"));
    expect(x("se")).toBe(x("spread"));
    const [estimation, testing] = world.islands[0]!.regions;
    expect(estimation!.box.x + estimation!.box.w).toBeLessThanOrEqual(testing!.box.x);
  });

  test("the focus's island is the main one, in the middle; no islands overlap", () => {
    const world = layoutWorld(library(units), unitId("loops"));
    const main = world.islands.find((island) => island.main)!;
    expect(main.name).toBe("Computing");
    expect(main.box.x + main.box.w / 2).toBeCloseTo(0);
    for (const [a, b] of pairs(world.islands)) expect(apart(a.box, b.box)).toBe(true);
  });

  test("without a focus the biggest island is the main one", () => {
    expect(layoutWorld(library(units)).islands.find((island) => island.main)!.name).toBe("Statistics");
  });

  test("links know when they cross regions, and roads bundle them between regions and between islands", () => {
    const world = layoutWorld(library([...units, unit("recursion", "Programming", ["sampling", "se"])]));
    expect(world.links.filter((link) => link.across).map((link) => [link.from.unit.title, link.to.unit.title])).toEqual([
      ["se", "p"],
      ["sampling", "recursion"],
      ["se", "recursion"],
    ]);
    expect(world.regionRoads.map((road) => [road.from.region.name, road.to.region.name, road.links])).toEqual([
      ["Estimation", "Testing", 1],
      ["Estimation", "Programming", 2],
    ]);
    expect(world.islandRoads.map((road) => [road.from.name, road.to.name, road.links])).toEqual([["Statistics", "Computing", 2]]);
  });

  test("many ideas or regions that build on nothing wrap into a shape wider than tall, not one long column", () => {
    const loose = [...Array.from({ length: 12 }, (_, i) => unit(`idea${i}`, "Estimation")), ...Array.from({ length: 9 }, (_, i) => unit(`r${i}`, `Region ${i}`))];
    const many = { ...library(loose), regions: [...new Set(loose.map((u) => u.region))].map((id) => ({ id, name: id, island: "Statistics" })) };
    const world = layoutWorld(many);
    const island = world.islands[0]!;
    expect(island.box.w).toBeGreaterThan(island.box.h);
    const estimation = island.regions.find((r) => r.region.name === "Estimation")!;
    expect(estimation.box.w).toBeGreaterThan(estimation.box.h);
    for (const [a, b] of pairs(island.regions)) expect(apart(a.box, b.box)).toBe(true);
  });

  test("a cycle in the map, between ideas or between regions, does not hang the layout", () => {
    const world = layoutWorld(library([unit("a", "T", ["b"]), unit("b", "T", ["a"]), unit("c", "Testing", ["d"]), unit("d", "Estimation", ["c"])]));
    expect(world.at.size).toBe(4);
  });

  test("a view of one idea is not a close up, and an empty view shows the world", () => {
    const world = layoutWorld(library(units));
    expect(viewOf(world, [unitId("ci")]).w).toBe(660);
    expect(viewOf(world, [])).toEqual(world.bounds);
  });
});

describe("storyLinks", () => {
  const world = layoutWorld(library([unit("a", "T"), unit("b", "T", ["a"]), unit("c", "T", ["b"]), unit("d", "T", ["a"])]));
  const titles = (links: ReturnType<typeof storyLinks>) => links.map((link) => `${link.from.unit.title}>${link.to.unit.title}`).sort();

  test("no story, no links", () => {
    expect(storyLinks(world, {})).toEqual([]);
  });

  test("links between ideas in the story show, and every link of the picked idea", () => {
    expect(titles(storyLinks(world, { story: new Set([unitId("a"), unitId("b")]) }))).toEqual(["a>b"]);
    expect(titles(storyLinks(world, { picked: unitId("a") }))).toEqual(["a>b", "a>d"]);
    expect(titles(storyLinks(world, { story: new Set([unitId("b"), unitId("c")]), picked: unitId("d") }))).toEqual(["a>d", "b>c"]);
  });
});
