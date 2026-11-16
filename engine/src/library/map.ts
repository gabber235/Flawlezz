import { regionId, unitId, type Library, type Region, type RegionId, type Unit, type UnitId, type UnitSource } from "@flawlezz/protocol";
import type { Idea } from "./reader.ts";

/** The parts of the library that make up the map. */
export type MapPart = Pick<Library, "units" | "regions" | "aside">;

/** Titles, regions and islands match when they differ only in case, spacing or punctuation. */
export const keyOf = (name: string) =>
  name
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();

/** The idea among `units` with this title, matched the same way reads merge. */
export function findUnit(units: readonly Unit[], title: string): Unit | undefined {
  const key = keyOf(title);
  return units.find((unit) => keyOf(unit.title) === key);
}

/** The region with this name, matched the same way reads merge. */
export function findRegion(regions: readonly Region[], name: string): Region | undefined {
  const key = keyOf(name);
  return regions.find((region) => keyOf(region.name) === key);
}

/** The island name as the map already spells it, or `name` itself for a new island. */
export function islandNamed(regions: readonly Region[], name: string): string {
  const key = keyOf(name);
  return regions.find((region) => keyOf(region.island) === key)?.island ?? name.trim();
}

/**
 * The region named `name`, or a new one on `island` (spelled as the map already spells it).
 * Returns the regions, with the new one added when there was none.
 */
export function regionFor(regions: readonly Region[], name: string, island: string, newId: () => string): { readonly regions: readonly Region[]; readonly region: Region } {
  const found = findRegion(regions, name);
  if (found) return { regions, region: found };
  const region: Region = { id: regionId(newId()), name: name.trim(), island: islandNamed(regions, island) };
  return { regions: [...regions, region], region };
}

/** Drops regions that no idea sits in any more, on the map or set aside. */
export function withoutEmptyRegions<M extends MapPart>(map: M): M {
  const used = new Set<RegionId>([...map.units, ...map.aside].map((unit) => unit.region));
  return map.regions.every((region) => used.has(region.id)) ? map : { ...map, regions: map.regions.filter((region) => used.has(region.id)) };
}

/**
 * Adds what one read found to the map. An idea whose title is already on the map adds its
 * source there instead of a copy; one the learner set aside gains the source but stays aside.
 * A new idea lands in its region, which is found by name or added on its island. "Needs"
 * resolve by title to ideas on the map or set aside, old or new; unknown titles are dropped.
 * Returns a new map.
 */
export function mergeIdeas(map: MapPart, ideas: readonly Idea[], source: UnitSource, newId: () => string): MapPart {
  const units = [...map.units];
  const aside = [...map.aside];
  let regions = map.regions;
  /** Where each title lives: on the map or aside, at an index. */
  const byKey = new Map<string, { readonly list: Unit[]; readonly index: number }>([
    ...aside.map((unit, index) => [keyOf(unit.title), { list: aside, index }] as const),
    ...units.map((unit, index) => [keyOf(unit.title), { list: units, index }] as const),
  ]);

  const places = ideas.map((idea) => {
    const found = byKey.get(keyOf(idea.title));
    if (found) {
      const unit = found.list[found.index]!;
      const seen = unit.from.some((s) => s.material === source.material && s.where === source.where);
      if (!seen) found.list[found.index] = { ...unit, from: [...unit.from, source] };
      return found;
    }
    const placed = regionFor(regions, idea.region, idea.island, newId);
    regions = placed.regions;
    units.push({ id: unitId(newId()), title: idea.title.trim(), summary: idea.summary.trim(), region: placed.region.id, needs: [], from: [source] });
    const place = { list: units, index: units.length - 1 };
    byKey.set(keyOf(idea.title), place);
    return place;
  });

  ideas.forEach((idea, position) => {
    const { list, index } = places[position]!;
    const unit = list[index]!;
    const needs = new Set<UnitId>(unit.needs);
    for (const title of idea.needs) {
      const need = byKey.get(keyOf(title));
      const needed = need?.list[need.index];
      if (needed && needed.id !== unit.id) needs.add(needed.id);
    }
    if (needs.size !== unit.needs.length) list[index] = { ...unit, needs: [...needs] };
  });
  return { units, regions, aside };
}

/**
 * The map of a library as saved, in today's shape. Libraries saved before regions had a topic
 * per idea: each topic becomes a region on an island of the same name, for the learner to
 * regroup. Libraries saved before set-aside ideas have none.
 */
export function upgradeMap(saved: Library, newId: () => string): MapPart {
  if (saved.regions) return { units: saved.units, regions: saved.regions, aside: saved.aside ?? [] };
  let regions: readonly Region[] = [];
  const units = saved.units.map((old) => {
    const { topic, ...unit } = old as Unit & { readonly topic?: string };
    const name = topic?.trim() || "From our conversation";
    const placed = regionFor(regions, name, name, newId);
    regions = placed.regions;
    return { ...unit, region: placed.region.id };
  });
  return { units, regions, aside: saved.aside ?? [] };
}
