import {
	type Library,
	type Region,
	type RegionId,
	regionId,
	type Unit,
	type UnitId,
	type UnitSource,
	unitId,
} from "@flawlezz/protocol";
import type { Idea } from "./reader.ts";

/** The parts of the library that make up the map. */
export type MapPart = Pick<Library, "units" | "regions">;

/**
 * Titles, regions and islands match when they differ only in case, spacing, punctuation or
 * Unicode form. Combining marks are part of a word: they carry the vowels of Hindi and the
 * accents of decomposed text, which PDFs often hold.
 */
export const keyOf = (name: string) =>
	name
		.normalize("NFKC")
		.toLowerCase()
		.replace(/[^\p{L}\p{M}\p{N}]+/gu, " ")
		.trim();

/** The idea among `units` with this title, matched the same way reads merge. */
export function findUnit(
	units: readonly Unit[],
	title: string,
): Unit | undefined {
	const key = keyOf(title);
	return units.find((unit) => keyOf(unit.title) === key);
}

/**
 * The region with this name on `island`, matched the same way reads merge; with no island
 * named, the first with this name on any island. Two islands may each have a "Basics".
 */
export function findRegion(
	regions: readonly Region[],
	name: string,
	island?: string,
): Region | undefined {
	const key = keyOf(name);
	const on = island?.trim() ? keyOf(island) : undefined;
	return regions.find(
		(region) =>
			keyOf(region.name) === key &&
			(on === undefined || keyOf(region.island) === on),
	);
}

/** The island name as the map already spells it, or `name` itself for a new island. */
export function islandNamed(regions: readonly Region[], name: string): string {
	const key = keyOf(name);
	return (
		regions.find((region) => keyOf(region.island) === key)?.island ??
		name.trim()
	);
}

/** Where an idea goes: a region by name, on an island when one is named. */
export interface Place {
	readonly region: string;
	readonly island?: string | undefined;
}

/**
 * The region for `place`: the one with its name on the island it names, or, when it names
 * none, on `otherwise` first and then on any island. Else a new region on the named island,
 * or on `otherwise`, spelled as the map already spells it. Returns the regions, with the new
 * one added when there was none. Every way an idea is placed goes through here.
 */
export function placeIn(
	regions: readonly Region[],
	place: Place,
	otherwise: string,
	newId: () => string,
): { readonly regions: readonly Region[]; readonly region: Region } {
	const found = place.island?.trim()
		? findRegion(regions, place.region, place.island)
		: (findRegion(regions, place.region, otherwise) ??
			findRegion(regions, place.region));
	if (found) {
		return { regions, region: found };
	}
	const region: Region = {
		id: regionId(newId()),
		name: place.region.trim(),
		island: islandNamed(regions, place.island?.trim() || otherwise),
	};
	return { regions: [...regions, region], region };
}

/** Drops regions that no idea sits in any more, on the map or set aside. */
export function withoutEmptyRegions<M extends MapPart>(map: M): M {
	const used = new Set<RegionId>(map.units.map((unit) => unit.region));
	return map.regions.every((region) => used.has(region.id))
		? map
		: { ...map, regions: map.regions.filter((region) => used.has(region.id)) };
}

/**
 * Adds what one read found to the map. An idea whose title is already there adds its source
 * instead of a copy, and one the learner set aside stays aside. A new idea lands in its region
 * (see `placeIn`). "Needs" resolve by title to ideas old or new; unknown titles are dropped.
 * Returns a new map.
 */
export function mergeIdeas(
	map: MapPart,
	ideas: readonly Idea[],
	source: UnitSource,
	newId: () => string,
): MapPart {
	const units = [...map.units];
	let { regions } = map;
	const byKey = new Map(units.map((unit, index) => [keyOf(unit.title), index]));
	/** The idea at `index`; every index here comes from `byKey`, so the idea is there. */
	const unitAt = (index: number): Unit => {
		const unit = units[index];
		if (unit === undefined) {
			throw new Error(`the map has no idea at ${index}`);
		}
		return unit;
	};

	const places = ideas.map((idea) => {
		const found = byKey.get(keyOf(idea.title));
		if (found !== undefined) {
			const unit = unitAt(found);
			const seen = unit.from.some(
				(s) => s.material === source.material && s.where === source.where,
			);
			if (!seen) {
				units[found] = { ...unit, from: [...unit.from, source] };
			}
			return { idea, index: found };
		}
		const placed = placeIn(
			regions,
			{ region: idea.region, island: idea.island },
			idea.island,
			newId,
		);
		({ regions } = placed);
		units.push({
			id: unitId(newId()),
			title: idea.title.trim(),
			summary: idea.summary.trim(),
			region: placed.region.id,
			needs: [],
			from: [source],
		});
		byKey.set(keyOf(idea.title), units.length - 1);
		return { idea, index: units.length - 1 };
	});

	for (const { idea, index } of places) {
		const unit = unitAt(index);
		const needs = new Set<UnitId>(unit.needs);
		for (const title of idea.needs) {
			const need = byKey.get(keyOf(title));
			const needed = need === undefined ? undefined : units[need];
			if (needed && needed.id !== unit.id) {
				needs.add(needed.id);
			}
		}
		if (needs.size !== unit.needs.length) {
			units[index] = { ...unit, needs: [...needs] };
		}
	}
	return { units, regions };
}

/**
 * The map of a library as saved, in today's shape. Libraries saved before regions had a topic
 * per idea: each topic becomes a region on an island of the same name, for the learner to
 * regroup.
 */
export function upgradeMap(
	saved: Pick<Library, "units"> & Partial<Pick<Library, "regions">>,
	newId: () => string,
): MapPart {
	if (saved.regions) {
		return { units: saved.units, regions: saved.regions };
	}
	let regions: readonly Region[] = [];
	const units = saved.units.map((old) => {
		const { topic, ...unit } = old as Unit & { readonly topic?: string };
		const name = topic?.trim() || "From our conversation";
		const placed = placeIn(
			regions,
			{ region: name, island: name },
			name,
			newId,
		);
		({ regions } = placed);
		return { ...unit, region: placed.region.id };
	});
	return { units, regions };
}
