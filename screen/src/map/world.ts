import type { Library, Unit, UnitId } from "@flawlezz/protocol";

/** A rectangle in map units. */
export interface Box {
  readonly x: number;
  readonly y: number;
  readonly w: number;
  readonly h: number;
}

export interface PlacedUnit {
  readonly unit: Unit;
  /** Centre of its dot, in map units. */
  readonly x: number;
  readonly y: number;
}

export interface Island {
  readonly topic: string;
  /** The island's outline, around its ideas. */
  readonly box: Box;
  /** The island holding the idea in focus, or the biggest one: drawn larger, in the middle. */
  readonly main: boolean;
  readonly units: readonly PlacedUnit[];
}

export interface Link {
  readonly from: PlacedUnit;
  readonly to: PlacedUnit;
  /** It crosses from one island to another. */
  readonly across: boolean;
}

export interface World {
  readonly islands: readonly Island[];
  readonly links: readonly Link[];
  /** Everything, with the sea around it. */
  readonly bounds: Box;
  readonly at: ReadonlyMap<UnitId, PlacedUnit>;
}

const column = 160;
const row = 84;
const shore = { x: 80, top: 64, bottom: 56 };
const sea = 70;

/**
 * Lays the map out as a world of islands, one per topic. Within an island, ideas stand in
 * columns by how much they build on (foundations left), so a lesson's path reads left to
 * right. The main island sits in the middle; the others are placed around it, nearest first,
 * without overlapping. The same library always gives the same world.
 */
export function layoutWorld(library: Library, focus?: UnitId): World {
  const regionNames = new Map(library.regions.map((region) => [region.id, region.name]));
  const topicOf = (unit: Unit) => regionNames.get(unit.region) ?? "";
  const topics = Map.groupBy(library.units, topicOf);
  const focusUnit = library.units.find((unit) => unit.id === focus);
  const focusTopic = focusUnit && topicOf(focusUnit);
  const mainTopic = focusTopic ?? [...topics].sort(([, a], [, b]) => b.length - a.length)[0]?.[0];

  const local = [...topics].map(([topic, units]) => ({ topic, ...arrange(units) }));
  // The main island first, then the biggest, so large islands get the near spots.
  local.sort((a, b) => Number(b.topic === mainTopic) - Number(a.topic === mainTopic) || b.units.length - a.units.length);

  const placed: Box[] = [];
  const islands = local.map(({ topic, units, size }) => {
    const box = place(size, placed);
    placed.push(box);
    return {
      topic,
      box,
      main: topic === mainTopic,
      units: units.map(({ unit, x, y }) => ({ unit, x: box.x + x, y: box.y + y })),
    };
  });

  const at = new Map(islands.flatMap((island) => island.units.map((placedUnit) => [placedUnit.unit.id, placedUnit] as const)));
  const links = islands.flatMap((island) =>
    island.units.flatMap((to) =>
      to.unit.needs.flatMap((need) => {
        const from = at.get(need);
        return from ? [{ from, to, across: from.unit.region !== to.unit.region }] : [];
      }),
    ),
  );
  return { islands, links, bounds: grow(around(islands.map((island) => island.box)), sea), at };
}

/** Positions inside one island, relative to its top left corner, and the island's size. */
function arrange(units: readonly Unit[]): { units: { unit: Unit; x: number; y: number }[]; size: { w: number; h: number } } {
  const ids = new Set(units.map((unit) => unit.id));
  const byId = new Map(units.map((unit) => [unit.id, unit]));
  const depths = new Map<UnitId, number>();
  const depthOf = (unit: Unit, visiting: Set<UnitId>): number => {
    const known = depths.get(unit.id);
    if (known !== undefined) return known;
    if (visiting.has(unit.id)) return 0; // A cycle in the read map; break it here.
    visiting.add(unit.id);
    const needs = unit.needs.filter((need) => ids.has(need)).map((need) => depthOf(byId.get(need)!, visiting) + 1);
    const depth = Math.max(0, ...needs);
    depths.set(unit.id, depth);
    return depth;
  };
  const columns = Map.groupBy(units, (unit) => depthOf(unit, new Set()));
  const tallest = Math.max(...[...columns.values()].map((c) => c.length));
  const width = (Math.max(...columns.keys()) + 1) * column;
  const height = tallest * row;
  const placed = [...columns].flatMap(([depth, members]) =>
    members.map((unit, index) => ({
      unit,
      x: shore.x + depth * column,
      // Each column is centred on the island's height.
      y: shore.top + (height - members.length * row) / 2 + index * row,
    })),
  );
  return { units: placed, size: { w: width - column + shore.x * 2, h: height - row + shore.top + shore.bottom } };
}

/** The first spot for an island of `size` that keeps clear of the placed ones: the middle, then outward rings. */
function place(size: { w: number; h: number }, placed: readonly Box[]): Box {
  const at = (cx: number, cy: number): Box => ({ x: cx - size.w / 2, y: cy - size.h / 2, w: size.w, h: size.h });
  if (placed.length === 0) return at(0, 0);
  for (let radius = 120; ; radius += 40) {
    // Wider than tall: the window is too.
    for (let step = 0; step < 36; step++) {
      const angle = (step / 36) * Math.PI * 2;
      const box = at(Math.cos(angle) * radius * 1.5, Math.sin(angle) * radius);
      if (placed.every((other) => !overlaps(grow(box, sea / 2), other))) return box;
    }
  }
}

const overlaps = (a: Box, b: Box) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;

export const grow = (box: Box, by: number): Box => ({ x: box.x - by, y: box.y - by, w: box.w + by * 2, h: box.h + by * 2 });

/** The smallest box around all of `boxes`. */
export function around(boxes: readonly Box[]): Box {
  if (boxes.length === 0) return { x: -200, y: -120, w: 400, h: 240 };
  const left = Math.min(...boxes.map((b) => b.x));
  const top = Math.min(...boxes.map((b) => b.y));
  const right = Math.max(...boxes.map((b) => b.x + b.w));
  const bottom = Math.max(...boxes.map((b) => b.y + b.h));
  return { x: left, y: top, w: right - left, h: bottom - top };
}

/** A view of the ideas `ids` and a little around them, at least `minimum` wide so a single idea is not a close-up. */
export function viewOf(world: World, ids: readonly UnitId[], minimum = 660): Box {
  const dots = ids.flatMap((id) => {
    const placed = world.at.get(id);
    return placed ? [{ x: placed.x, y: placed.y, w: 0, h: 0 }] : [];
  });
  if (dots.length === 0) return world.bounds;
  // Room for the labels under and beside the dots, so a close view never cuts a neighbour's name.
  const box = grow(around(dots), 160);
  const w = Math.max(box.w, minimum);
  const h = Math.max(box.h, minimum * 0.55);
  return { x: box.x + box.w / 2 - w / 2, y: box.y + box.h / 2 - h / 2, w, h };
}
