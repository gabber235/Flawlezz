import {
	onMap,
	type Library,
	type Region,
	type RegionId,
	type Unit,
	type UnitId,
} from "@flawlezz/protocol";

function placeRegion(
	region: Region,
	members: readonly Unit[],
	units: ReadonlyMap<UnitId, Unit>,
	regions: ReadonlyMap<RegionId, Region>,
): RegionPlace {
	const inside = new Set(members.map((unit) => unit.id));
	const ideas = inOrder(
		members,
		(unit) => unit.id,
		(id) => units.get(id)?.needs ?? [],
	);
	const index = new Map(ideas.map((unit, position) => [unit.id, position]));
	const arcs = withoutImplied(ideas, (unit) =>
		unit.needs.filter((need) => inside.has(need) && need !== unit.id),
	)
		.flatMap(([from, to]) => {
			const [a, b] = [index.get(from), index.get(to)];
			return a === undefined || b === undefined ? [] : [{ from: a, to: b }];
		})
		// A link that closes a circle would run back up the list; the order already broke it there.
		.filter((arc) => arc.from < arc.to)
		.sort((a, b) => a.to - b.to || a.from - b.from);
	const outside = new Map(
		ideas.flatMap((unit) => {
			const needs = unit.needs.flatMap((need) => {
				const other = units.get(need);
				// A need in a region the library does not list has nowhere to point to.
				const home = other && regions.get(other.region);
				return other && home && !inside.has(need)
					? [{ unit: other, region: home }]
					: [];
			});
			return needs.length > 0 ? [[unit.id, needs] as const] : [];
		}),
	);
	return { region, ideas, arcs, outside };
}

/**
 * `items` ordered so each comes after what it builds on (by depth, then as given). A cycle is
 * broken where it closes.
 */
function inOrder<T, Id>(
	items: readonly T[],
	idOf: (item: T) => Id,
	needs: (id: Id) => readonly Id[],
): T[] {
	const present = new Set(items.map(idOf));
	const depths = new Map<Id, number>();
	const depthOf = (id: Id, visiting: Set<Id>): number => {
		const known = depths.get(id);
		if (known !== undefined) {
			return known;
		}
		if (visiting.has(id)) {
			return 0;
		}
		visiting.add(id);
		const depth = Math.max(
			0,
			...needs(id)
				.filter((need) => need !== id && present.has(need))
				.map((need) => depthOf(need, visiting) + 1),
		);
		visiting.delete(id);
		depths.set(id, depth);
		return depth;
	};
	return items
		.map((item, position) => ({
			item,
			position,
			depth: depthOf(idOf(item), new Set()),
		}))
		.sort((a, b) => a.depth - b.depth || a.position - b.position)
		.map(({ item }) => item);
}

/** The links among `ideas` (in order) that no longer path implies, as [needed, needing] pairs. */
function withoutImplied(
	ideas: readonly Unit[],
	needsOf: (unit: Unit) => readonly UnitId[],
): [UnitId, UnitId][] {
	const byId = new Map(ideas.map((unit) => [unit.id, unit]));
	const needsOfId = (id: UnitId) => {
		const unit = byId.get(id);
		return unit ? needsOf(unit) : [];
	};
	/** Whether `to` builds on `from` through at least one idea in between. */
	const reachesThrough = (from: UnitId, to: UnitId): boolean => {
		const seen = new Set<UnitId>();
		const stack = needsOfId(to).filter((need) => need !== from);
		for (let id = stack.pop(); id !== undefined; id = stack.pop()) {
			if (id === from) {
				return true;
			}
			if (!seen.has(id)) {
				seen.add(id);
				stack.push(...needsOfId(id));
			}
		}
		return false;
	};
	return ideas.flatMap((unit) =>
		needsOf(unit)
			.filter((need) => !reachesThrough(need, unit.id))
			.map((need): [UnitId, UnitId] => [need, unit.id]),
	);
}

const grow = (box: Box, by: number): Box => ({
	x: box.x - by,
	y: box.y - by,
	w: box.w + by * 2,
	h: box.h + by * 2,
});

/** A rectangle in map units: the map's own CSS pixels before any zoom. */
export interface Box {
	readonly x: number;
	readonly y: number;
	readonly w: number;
	readonly h: number;
}

/** One idea building on another, as positions in its region's list: `from` comes first. */
export interface Arc {
	readonly from: number;
	readonly to: number;
}

/** An idea in another region that an idea builds on. */
export interface OutsideNeed {
	readonly unit: Unit;
	readonly region: Region;
}

/** A region as the map draws it: its ideas listed foundations first, and the arcs between them. */
export interface RegionPlace {
	readonly region: Region;
	readonly ideas: readonly Unit[];
	/** What builds on what inside the region, without links a longer path already implies. */
	readonly arcs: readonly Arc[];
	/** Per idea, what it builds on in other regions. */
	readonly outside: ReadonlyMap<UnitId, readonly OutsideNeed[]>;
}

/** A whole domain: its regions, foundations first. */
export interface IslandPlace {
	readonly name: string;
	/** The island holding the idea in focus, or the biggest: it comes first. */
	readonly main: boolean;
	readonly regions: readonly RegionPlace[];
}

export interface MapModel {
	readonly islands: readonly IslandPlace[];
}

/**
 * What the map shows, before it is placed: islands (the main one first, then the biggest),
 * their regions, and each region's ideas, each listed so what an idea builds on comes before
 * it. The same library always gives the same map.
 */
export function mapModel(library: Library, focus?: UnitId): MapModel {
	const regions = new Map(library.regions.map((region) => [region.id, region]));
	const ideas = onMap(library.units);
	const byRegion = Map.groupBy(ideas, (unit) => unit.region);
	const units = new Map(ideas.map((unit) => [unit.id, unit]));
	const byIsland = Map.groupBy(
		library.regions.filter((region) => byRegion.has(region.id)),
		(region) => region.island,
	);
	const size = (members: readonly Region[]) =>
		members.reduce(
			(sum, region) => sum + (byRegion.get(region.id)?.length ?? 0),
			0,
		);
	const focusRegion = focus && units.get(focus)?.region;
	const main =
		(focusRegion && regions.get(focusRegion)?.island) ??
		[...byIsland].sort(([, a], [, b]) => size(b) - size(a))[0]?.[0];

	const islands = [...byIsland].map(([name, members]): IslandPlace => {
		const regionNeeds = (id: RegionId) =>
			(byRegion.get(id) ?? []).flatMap((unit) =>
				unit.needs.flatMap((need) => units.get(need)?.region ?? []),
			);
		const ordered = inOrder(members, (region) => region.id, regionNeeds);
		return {
			name,
			main: name === main,
			regions: ordered.map((region) =>
				placeRegion(region, byRegion.get(region.id) ?? [], units, regions),
			),
		};
	});
	islands.sort(
		(a, b) =>
			Number(b.main) - Number(a.main) ||
			size(b.regions.map((r) => r.region)) -
				size(a.regions.map((r) => r.region)),
	);
	return { islands };
}

/** The smallest box around all of `boxes`. */
export function around(boxes: readonly Box[]): Box {
	const left = Math.min(...boxes.map((b) => b.x));
	const top = Math.min(...boxes.map((b) => b.y));
	const right = Math.max(...boxes.map((b) => b.x + b.w));
	const bottom = Math.max(...boxes.map((b) => b.y + b.h));
	return { x: left, y: top, w: right - left, h: bottom - top };
}

/** The key of the box under `point`, or else of the box whose centre is closest to it. */
export function nearest<K>(
	boxes: ReadonlyMap<K, Box>,
	point: { x: number; y: number },
): K | undefined {
	let best: { key: K; distance: number } | undefined;
	for (const [key, box] of boxes) {
		const inside =
			point.x >= box.x &&
			point.x <= box.x + box.w &&
			point.y >= box.y &&
			point.y <= box.y + box.h;
		const distance = inside
			? -1
			: Math.hypot(box.x + box.w / 2 - point.x, box.y + box.h / 2 - point.y);
		if (!best || distance < best.distance) {
			best = { key, distance };
		}
	}
	return best?.key;
}

/**
 * A view of the ideas `ids` (where `at` says they are) and `room` around them, at least
 * `minimum` wide so a single idea is not a close-up. With none of them on the map, all of it.
 */
export function viewOf(
	at: ReadonlyMap<UnitId, Box>,
	bounds: Box,
	ids: readonly UnitId[],
	minimum = 660,
	room = 120,
): Box {
	const boxes = ids.flatMap((id) => at.get(id) ?? []);
	if (boxes.length === 0) {
		return bounds;
	}
	const box = grow(around(boxes), room);
	const w = Math.max(box.w, minimum);
	const h = Math.max(box.h, minimum * 0.55);
	return { x: box.x + box.w / 2 - w / 2, y: box.y + box.h / 2 - h / 2, w, h };
}

/** Room kept around the ideas that matter when the camera must zoom out to show them all. */
const closeRoom = 24;

/**
 * What the camera must show all of: the ideas of the region the learner opened, else those
 * named to stay in view, else those looked at (a look over all of the map names none). Close
 * around them: a wide room or a minimum width would zoom a small screen out further than the
 * ideas need.
 */
export function whatMatters(
	at: ReadonlyMap<UnitId, Box>,
	bounds: Box,
	{
		opened,
		around: named,
		look,
	}: {
		opened?: readonly UnitId[] | undefined;
		around?: readonly UnitId[] | undefined;
		look: readonly UnitId[] | "all";
	},
): Box | undefined {
	const ids = opened ?? named ?? (look === "all" ? undefined : look);
	return ids && viewOf(at, bounds, ids, 0, closeRoom);
}
