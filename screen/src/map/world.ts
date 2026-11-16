import type { Library, Region, RegionId, Unit, UnitId } from "@flawlezz/protocol";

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

/** A region on its island: its outline around its ideas. */
export interface PlacedRegion {
  readonly region: Region;
  readonly box: Box;
  readonly units: readonly PlacedUnit[];
}

/** A whole domain: its land around its regions. */
export interface Island {
  readonly name: string;
  readonly box: Box;
  /** The island holding the idea in focus, or the biggest one: in the middle. */
  readonly main: boolean;
  readonly regions: readonly PlacedRegion[];
}

/** One idea building on another. */
export interface Link {
  readonly from: PlacedUnit;
  readonly to: PlacedUnit;
  /** It crosses from one region to another. */
  readonly across: boolean;
}

/** The links between two places, bundled into one road; `from` holds the first idea built on. */
export interface Road<Place> {
  readonly from: Place;
  readonly to: Place;
  readonly links: number;
}

export interface World {
  readonly islands: readonly Island[];
  readonly links: readonly Link[];
  /** Links between regions, bundled per pair of regions. */
  readonly regionRoads: readonly Road<PlacedRegion>[];
  /** Links between islands, bundled per pair of islands. */
  readonly islandRoads: readonly Road<Island>[];
  /** Everything, with the sea around it. */
  readonly bounds: Box;
  readonly at: ReadonlyMap<UnitId, PlacedUnit>;
}

const column = 160;
const row = 84;
/** Room inside a region around its ideas, with its name on top. */
const regionShore = { x: 80, top: 64, bottom: 56 };
/** Room inside an island around its regions, with its name on top. */
const islandShore = { x: 48, top: 96, bottom: 48 };
const regionGap = 40;
const sea = 70;

/**
 * Lays the map out as a world of islands, one per domain, each holding its regions. Ideas
 * stand in columns within their region by how much they build on, and regions in columns
 * within their island the same way (foundations left), so a path reads left to right. The
 * main island sits in the middle; the others are placed around it, nearest first, without
 * overlapping. The same library always gives the same world.
 */
export function layoutWorld(library: Library, focus?: UnitId): World {
  const regions = new Map(library.regions.map((region) => [region.id, region]));
  const byRegion = Map.groupBy(library.units, (unit) => unit.region);
  const regionOf = new Map(library.units.map((unit) => [unit.id, unit.region]));
  const byIsland = Map.groupBy(
    library.regions.filter((region) => byRegion.has(region.id)),
    (region) => region.island,
  );
  const ideasOn = (members: readonly Region[]) => members.reduce((sum, region) => sum + byRegion.get(region.id)!.length, 0);
  const focusRegion = focus && regionOf.get(focus);
  const mainIsland = (focusRegion && regions.get(focusRegion)?.island) ?? [...byIsland].sort(([, a], [, b]) => ideasOn(b) - ideasOn(a))[0]?.[0];

  const local = [...byIsland].map(([name, members]) => ({ name, ideas: ideasOn(members), ...arrangeIsland(members, byRegion, regionOf) }));
  // The main island first, then the biggest, so large islands get the near spots.
  local.sort((a, b) => Number(b.name === mainIsland) - Number(a.name === mainIsland) || b.ideas - a.ideas);

  const placed: Box[] = [];
  const islands = local.map(({ name, regions: inner, size }): Island => {
    const box = place(size, placed);
    placed.push(box);
    return {
      name,
      box,
      main: name === mainIsland,
      regions: inner.map(({ region, box: at, units }) => ({
        region,
        box: { ...at, x: box.x + at.x, y: box.y + at.y },
        units: units.map(({ unit, x, y }) => ({ unit, x: box.x + x, y: box.y + y })),
      })),
    };
  });

  const placedRegions = new Map(islands.flatMap((island) => island.regions.map((region) => [region.region.id, { region, island }] as const)));
  const at = new Map(islands.flatMap((island) => island.regions.flatMap((region) => region.units.map((unit) => [unit.unit.id, unit] as const))));
  const links = [...at.values()].flatMap((to) =>
    to.unit.needs.flatMap((need) => {
      const from = at.get(need);
      return from ? [{ from, to, across: from.unit.region !== to.unit.region }] : [];
    }),
  );
  const regionRoads = bundle(
    links.filter((link) => link.across),
    (unit) => placedRegions.get(unit.region)!.region,
  );
  const islandRoads = bundle(
    links.filter((link) => placedRegions.get(link.from.unit.region)!.island !== placedRegions.get(link.to.unit.region)!.island),
    (unit) => placedRegions.get(unit.region)!.island,
  );
  return { islands, links, regionRoads, islandRoads, bounds: grow(around(islands.map((island) => island.box)), sea), at };
}

/** The ideas `story` links between each other, and every link of the `picked` idea: the links worth drawing. */
export function storyLinks(world: World, { story, picked }: { readonly story?: ReadonlySet<UnitId>; readonly picked?: UnitId }): Link[] {
  return world.links.filter((link) => (story?.has(link.from.unit.id) && story.has(link.to.unit.id)) || link.from.unit.id === picked || link.to.unit.id === picked);
}

/** Links grouped per pair of places, in the order the pairs first appear. */
function bundle<Place>(links: readonly Link[], placeOf: (unit: Unit) => Place): Road<Place>[] {
  const roads = new Map<Place, Map<Place, { from: Place; to: Place; links: number }>>();
  const order: { from: Place; to: Place; links: number }[] = [];
  for (const link of links) {
    const from = placeOf(link.from.unit);
    const to = placeOf(link.to.unit);
    const road = roads.get(from)?.get(to) ?? roads.get(to)?.get(from);
    if (road) road.links++;
    else {
      const fresh = { from, to, links: 1 };
      roads.set(from, (roads.get(from) ?? new Map()).set(to, fresh));
      order.push(fresh);
    }
  }
  return order;
}

/** Depth of each item by what it builds on among `items`: 0 for foundations. A cycle is broken where it closes. */
function depths<Id>(items: readonly Id[], needs: (id: Id) => readonly Id[]): Map<Id, number> {
  const known = new Map<Id, number>();
  const present = new Set(items);
  const depthOf = (id: Id, visiting: Set<Id>): number => {
    const seen = known.get(id);
    if (seen !== undefined) return seen;
    if (visiting.has(id)) return 0;
    visiting.add(id);
    const depth = Math.max(0, ...needs(id).filter((need) => need !== id && present.has(need)).map((need) => depthOf(need, visiting) + 1));
    visiting.delete(id);
    known.set(id, depth);
    return depth;
  };
  for (const id of items) depthOf(id, new Set());
  return known;
}

/** How much wider than tall a crowd of unrelated places should be: the window is wide too. */
const aspect = 1.6;

/**
 * Columns of `items` by depth, each centred on the tallest; returns each item's top left
 * corner and the total size. A depth with more than fits a height that keeps the whole about
 * `aspect` times wider than tall wraps into several columns, so many unrelated items never
 * become one long column.
 */
function columns<T>(items: readonly T[], depthOf: (item: T) => number, sizeOf: (item: T) => { w: number; h: number }, gap: number): { at: Map<T, { x: number; y: number }>; size: { w: number; h: number } } {
  const area = items.reduce((sum, item) => sum + (sizeOf(item).w + gap) * (sizeOf(item).h + gap), 0);
  const limit = Math.max(Math.sqrt(area / aspect), ...items.map((item) => sizeOf(item).h));
  const heightOf = (members: readonly T[]) => members.reduce((sum, item) => sum + sizeOf(item).h, 0) + gap * (members.length - 1);
  const wrapped = [...Map.groupBy(items, depthOf)]
    .sort(([a], [b]) => a - b)
    .flatMap(([, members]) => {
      const split: T[][] = [[]];
      for (const item of members) {
        const current = split.at(-1)!;
        if (current.length > 0 && heightOf([...current, item]) > limit) split.push([item]);
        else current.push(item);
      }
      return split;
    });
  const tallest = Math.max(0, ...wrapped.map(heightOf));
  const at = new Map<T, { x: number; y: number }>();
  let x = 0;
  for (const members of wrapped) {
    let y = (tallest - heightOf(members)) / 2;
    for (const item of members) {
      at.set(item, { x, y });
      y += sizeOf(item).h + gap;
    }
    x += Math.max(...members.map((item) => sizeOf(item).w)) + gap;
  }
  return { at, size: { w: Math.max(0, x - gap), h: tallest } };
}

interface LocalRegion {
  readonly region: Region;
  readonly box: Box;
  readonly units: readonly PlacedUnit[];
}

/** Regions laid out within one island, relative to its top left corner, and the island's size. */
function arrangeIsland(members: readonly Region[], byRegion: ReadonlyMap<RegionId, readonly Unit[]>, regionOf: ReadonlyMap<UnitId, RegionId>): { regions: LocalRegion[]; size: { w: number; h: number } } {
  const inner = new Map(members.map((region) => [region.id, arrangeRegion(byRegion.get(region.id)!)]));
  const needs = (id: RegionId) => byRegion.get(id)!.flatMap((unit) => unit.needs.flatMap((need) => regionOf.get(need) ?? []));
  const depth = depths(
    members.map((region) => region.id),
    needs,
  );
  const { at, size } = columns(members, (region) => depth.get(region.id)!, (region) => inner.get(region.id)!.size, regionGap);
  const regions = [...at].map(([region, corner]) => {
    const local = inner.get(region.id)!;
    const x = islandShore.x + corner.x;
    const y = islandShore.top + corner.y;
    return { region, box: { x, y, ...local.size }, units: local.units.map(({ unit, x: ux, y: uy }) => ({ unit, x: x + ux, y: y + uy })) };
  });
  return { regions, size: { w: size.w + islandShore.x * 2, h: size.h + islandShore.top + islandShore.bottom } };
}

/** Ideas laid out within one region, relative to its top left corner, and the region's size. */
function arrangeRegion(units: readonly Unit[]): { units: PlacedUnit[]; size: { w: number; h: number } } {
  const depth = depths(
    units.map((unit) => unit.id),
    (id) => units.find((unit) => unit.id === id)!.needs,
  );
  const { at, size } = columns(units, (unit) => depth.get(unit.id)!, () => ({ w: column, h: row }), 0);
  return {
    units: [...at].map(([unit, corner]) => ({ unit, x: regionShore.x + corner.x, y: regionShore.top + corner.y })),
    size: { w: size.w - column + regionShore.x * 2, h: size.h - row + regionShore.top + regionShore.bottom },
  };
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
      if (placed.every((other) => !overlaps(grow(box, sea), other))) return box;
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
