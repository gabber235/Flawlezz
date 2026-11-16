import type {
	Knowledge,
	Library,
	Lesson,
	Region,
	Unit,
	UnitId,
} from "@flawlezz/protocol";
import Type, { type Static, type TSchema } from "typebox";
import {
	findRegion,
	findUnit,
	islandNamed,
	keyOf,
	placeIn,
	withoutEmptyRegions,
} from "./map.ts";

const title = (description: string) =>
	Type.String({ minLength: 1, maxLength: 120, description });
const name = (description: string) =>
	Type.String({ minLength: 1, maxLength: 80, description });
const regionName = (description: string) =>
	name(
		`${description} When two islands have a region of that name, write "Island: Region".`,
	);
const change = <Op extends string, Fields extends Record<string, TSchema>>(
	op: Op,
	description: string,
	fields: Fields,
) => Type.Object({ op: Type.Literal(op), ...fields }, { description });

/** A change that cannot apply, in words the tutor can act on. */
class Refused extends Error {}

type Edit<Op extends MapChange["op"]> = Extract<MapChange, { op: Op }>;

function bringBack(library: Library, edit: Edit<"bring-back">): Library {
	const unit = findUnit(library.units, edit.idea);
	if (!unit?.aside) {
		refuse(`No idea called "${edit.idea}" is set aside.`);
	}
	return {
		...library,
		units: library.units.map((u) => (u.id === unit.id ? withoutAside(u) : u)),
	};
}

function renameIdea(library: Library, edit: Edit<"rename">): Library {
	const unit = idea(library, edit.idea);
	const taken = findUnit(library.units, edit.to);
	if (taken && taken.id !== unit.id) {
		refuse(
			`There is already an idea called "${taken.title}". Merge the two instead.`,
		);
	}
	return updateIdea(library, unit.id, { title: edit.to.trim() });
}

function linkIdeas(library: Library, edit: Edit<"link">): Library {
	const unit = idea(library, edit.idea);
	const needed = idea(library, edit.needs);
	if (unit.id === needed.id) {
		refuse(`"${unit.title}" cannot build on itself.`);
	}
	return unit.needs.includes(needed.id)
		? library
		: updateIdea(library, unit.id, { needs: [...unit.needs, needed.id] });
}

function moveIdea(
	library: Library,
	edit: Edit<"move">,
	newId: () => string,
): Library {
	const unit = idea(library, edit.idea);
	const home = library.regions.find((r) => r.id === unit.region)?.island;
	if (home === undefined) {
		throw new Error(
			`"${unit.title}" sits in no region, but every idea sits in a region that exists`,
		);
	}
	const placed = placeIn(
		library.regions,
		{ region: edit.region, island: edit.island },
		home,
		newId,
	);
	return updateIdea({ ...library, regions: placed.regions }, unit.id, {
		region: placed.region.id,
	});
}

function renameRegion(library: Library, edit: Edit<"rename-region">): Library {
	const area = region(library, edit.region);
	const taken = findRegion(library.regions, edit.to, area.island);
	if (taken && taken.id !== area.id) {
		refuse(
			`${area.island} already has a region called "${taken.name}". Merge the two instead.`,
		);
	}
	return updateRegion(library, area, { name: edit.to.trim() });
}

function moveRegion(library: Library, edit: Edit<"move-region">): Library {
	const area = region(library, edit.region);
	const island = islandNamed(library.regions, edit.island);
	const taken = findRegion(library.regions, area.name, island);
	if (taken && taken.id !== area.id) {
		refuse(
			`${island} already has a region called "${taken.name}". Merge the two instead.`,
		);
	}
	return updateRegion(library, area, { island });
}

function mergeRegion(library: Library, edit: Edit<"merge-region">): Library {
	const gone = region(library, edit.region);
	const kept = region(library, edit.into);
	if (gone.id === kept.id) {
		refuse(`"${gone.name}" cannot merge into itself.`);
	}
	return {
		...library,
		units: library.units.map((unit) =>
			unit.region === gone.id ? { ...unit, region: kept.id } : unit,
		),
	};
}

function renameIsland(library: Library, edit: Edit<"rename-island">): Library {
	const key = keyOf(edit.island);
	if (!library.regions.some((r) => keyOf(r.island) === key)) {
		refuse(
			`No island called "${edit.island}". Islands: ${islands(library.regions)}.`,
		);
	}
	const to = islandNamed(
		library.regions.filter((r) => keyOf(r.island) !== key),
		edit.to,
	);
	const regions = library.regions.map((r) =>
		keyOf(r.island) === key ? { ...r, island: to } : r,
	);
	const twice = regions.find((r, i) =>
		regions.some(
			(other, j) =>
				j < i &&
				keyOf(other.island) === keyOf(r.island) &&
				keyOf(other.name) === keyOf(r.name),
		),
	);
	if (twice) {
		refuse(
			`Both islands have a region called "${twice.name}". Merge or rename one first.`,
		);
	}
	return { ...library, regions };
}

function apply(
	library: Library,
	edit: MapChange,
	newId: () => string,
): Library {
	switch (edit.op) {
		case "delete":
			return dropIdea(
				library,
				(
					findUnit(library.units, edit.idea) ??
					refuse(`No idea called "${edit.idea}" on the map or set aside.`)
				).id,
			);
		case "set-aside":
			return updateIdea(library, idea(library, edit.idea).id, { aside: true });
		case "bring-back":
			return bringBack(library, edit);
		case "rename":
			return renameIdea(library, edit);
		case "describe":
			return updateIdea(library, idea(library, edit.idea).id, {
				summary: edit.summary.trim(),
			});
		case "merge":
			return mergeIdea(
				library,
				idea(library, edit.idea),
				idea(library, edit.into),
			);
		case "link":
			return linkIdeas(library, edit);
		case "unlink": {
			const unit = idea(library, edit.idea);
			const needed = idea(library, edit.needs);
			return updateIdea(library, unit.id, {
				needs: unit.needs.filter((id) => id !== needed.id),
			});
		}
		case "forget": {
			const { [idea(library, edit.idea).id]: _forgotten, ...knowledge } =
				library.knowledge;
			return { ...library, knowledge };
		}
		case "move":
			return moveIdea(library, edit, newId);
		case "rename-region":
			return renameRegion(library, edit);
		case "move-region":
			return moveRegion(library, edit);
		case "merge-region":
			return mergeRegion(library, edit);
		case "rename-island":
			return renameIsland(library, edit);
	}
}

function refuse(problem: string): never {
	throw new Refused(problem);
}

/** The idea on the map with this title. */
function idea(library: Library, wanted: string): Unit {
	const unit =
		findUnit(library.units, wanted) ??
		refuse(`No idea called "${wanted}" on the map.`);
	return unit.aside
		? refuse(`"${unit.title}" is set aside. Bring it back first.`)
		: unit;
}

/** The region with this name, or "Island: Region" when two islands have one of that name. */
function region(library: Library, wanted: string): Region {
	const key = keyOf(wanted);
	const named = library.regions.filter((r) => keyOf(r.name) === key);
	const [first, second] = named;
	if (first && !second) {
		return first;
	}
	if (second) {
		refuse(
			`More than one island has a region called "${wanted}": write ${named.map((r) => `"${r.island}: ${r.name}"`).join(" or ")}.`,
		);
	}
	const colon = wanted.indexOf(":");
	const found =
		colon > 0
			? findRegion(
					library.regions,
					wanted.slice(colon + 1),
					wanted.slice(0, colon),
				)
			: undefined;
	return (
		found ??
		refuse(
			`No region called "${wanted}". Regions: ${library.regions.map((r) => r.name).join(", ")}.`,
		)
	);
}

const islands = (regions: readonly Region[]) =>
	[...new Set(regions.map((r) => r.island))].join(", ");

/** The ideas that build on themselves through others, on the map or set aside. */
function inCircles(units: readonly Unit[]): ReadonlySet<UnitId> {
	const byId = new Map(units.map((unit) => [unit.id, unit]));
	const reaches = (from: UnitId, to: UnitId): boolean => {
		const seen = new Set<UnitId>();
		const stack = [...(byId.get(from)?.needs ?? [])];
		for (let id = stack.pop(); id !== undefined; id = stack.pop()) {
			if (id === to) {
				return true;
			}
			if (seen.has(id)) {
				continue;
			}
			seen.add(id);
			stack.push(...(byId.get(id)?.needs ?? []));
		}
		return false;
	};
	return new Set(
		units.filter((unit) => reaches(unit.id, unit.id)).map((unit) => unit.id),
	);
}

const withoutAside = ({ aside: _aside, ...unit }: Unit): Unit => unit;

function updateIdea(
	library: Library,
	id: UnitId,
	fields: Partial<
		Pick<Unit, "title" | "summary" | "needs" | "region" | "aside">
	>,
): Library {
	return {
		...library,
		units: library.units.map((unit) =>
			unit.id === id ? { ...unit, ...fields } : unit,
		),
	};
}

function updateRegion(
	library: Library,
	target: Region,
	fields: Partial<Pick<Region, "name" | "island">>,
): Library {
	return {
		...library,
		regions: library.regions.map((r) =>
			r.id === target.id ? { ...r, ...fields } : r,
		),
	};
}

/** The library without the idea `id`: gone, with every link to it and what was noted. Lessons keep their own title. */
function dropIdea(library: Library, id: UnitId): Library {
	const { [id]: _dropped, ...knowledge } = library.knowledge;
	const units = library.units.flatMap((unit) => {
		if (unit.id === id) {
			return [];
		}
		return unit.needs.includes(id)
			? [{ ...unit, needs: unit.needs.filter((need) => need !== id) }]
			: [unit];
	});
	return { ...library, knowledge, units };
}

const strength: Record<Knowledge["state"], number> = {
	"not-yet": 0,
	partly: 1,
	knows: 2,
};

/** What is known of two merged ideas: the stronger of `a` and `b`, `b` when equal and newer. */
function strongerKnowledge(
	a: Knowledge | undefined,
	b: Knowledge | undefined,
): Knowledge | undefined {
	if (!(a && b)) {
		return a ?? b;
	}
	const bWins =
		strength[b.state] > strength[a.state] ||
		(strength[b.state] === strength[a.state] && b.at > a.at);
	return bWins ? b : a;
}

/** `gone` folded into `kept`: sources and needs join, links and lessons point at `kept`, and the stronger knowledge (the newer when equal) stays. */
function mergeIdea(library: Library, gone: Unit, kept: Unit): Library {
	if (gone.id === kept.id) {
		refuse(`"${gone.title}" cannot merge into itself.`);
	}
	const from = [
		...kept.from,
		...gone.from.filter(
			(s) =>
				!kept.from.some(
					(k) => k.material === s.material && k.where === s.where,
				),
		),
	];
	const needs = [...new Set([...kept.needs, ...gone.needs])].filter(
		(id) => id !== kept.id && id !== gone.id,
	);
	const swap = (id: UnitId) => (id === gone.id ? kept.id : id);
	const units = library.units.flatMap((unit) => {
		if (unit.id === gone.id) {
			return [];
		}
		if (unit.id === kept.id) {
			return [{ ...unit, from, needs }];
		}
		return unit.needs.includes(gone.id)
			? [
					{
						...unit,
						needs: [...new Set(unit.needs.map(swap))].filter(
							(id) => id !== unit.id,
						),
					},
				]
			: [unit];
	});

	const best = strongerKnowledge(
		library.knowledge[kept.id],
		library.knowledge[gone.id],
	);
	const { [gone.id]: _gone, [kept.id]: _kept, ...others } = library.knowledge;
	const knowledge = best ? { ...others, [kept.id]: best } : others;

	const lessons = library.lessons.map((lesson): Lesson => {
		const swapped = swap(lesson.idea);
		const status =
			lesson.status.kind === "finished"
				? {
						...lesson.status,
						learned: [...new Set(lesson.status.learned.map(swap))],
					}
				: lesson.status;
		return { ...lesson, idea: swapped, status };
	});
	return { ...library, knowledge, lessons, units };
}

/** One change to the map. Ideas, regions and islands are named the way the map shows them. */
export const MapChangeSchema = Type.Union([
	change(
		"delete",
		"Take an idea away for good, with what you noted about it. It can come back only by being read or noted again.",
		{ idea: title("The idea, on the map or set aside.") },
	),
	change(
		"set-aside",
		"Take an idea off the map but keep it, with what you noted. Reading never brings it back.",
		{ idea: title("The idea.") },
	),
	change("bring-back", "Put an idea that was set aside back on the map.", {
		idea: title("The idea that was set aside."),
	}),
	change("rename", "Give an idea a new title.", {
		idea: title("The idea."),
		to: title("Its new title."),
	}),
	change("describe", "Rewrite an idea's summary.", {
		idea: title("The idea."),
		summary: Type.String({
			minLength: 1,
			maxLength: 600,
			description: "One or two sentences.",
		}),
	}),
	change(
		"merge",
		"Fold an idea into another: its sources, links, lessons and what you noted move over.",
		{ idea: title("The idea that goes."), into: title("The idea that stays.") },
	),
	change("link", "Note that an idea builds on another.", {
		idea: title("The idea."),
		needs: title("The idea it builds on."),
	}),
	change("unlink", "Note that an idea does not build on another after all.", {
		idea: title("The idea."),
		needs: title("The idea it no longer builds on."),
	}),
	change(
		"forget",
		"Drop what you noted about the learner on an idea, so it shows as not probed.",
		{ idea: title("The idea.") },
	),
	change(
		"move",
		"Put an idea in another region. A new region lands on the idea's island unless you name one.",
		{
			idea: title("The idea."),
			region: name("The region, existing or new."),
			island: Type.Optional(
				name(
					"The island of the region: needed for a new region elsewhere, or when two islands have a region of that name.",
				),
			),
		},
	),
	change("rename-region", "Give a region a new name.", {
		region: regionName("The region."),
		to: name("Its new name."),
	}),
	change(
		"move-region",
		"Move a region, with its ideas, to another island, existing or new.",
		{ region: regionName("The region."), island: name("The island.") },
	),
	change("merge-region", "Move every idea of a region into another region.", {
		region: regionName("The region that goes."),
		into: regionName("The region that stays."),
	}),
	change(
		"rename-island",
		"Give an island a new name. An island's name that is already used joins the two islands.",
		{ island: name("The island."), to: name("Its new name.") },
	),
]);

export type MapChange = Static<typeof MapChangeSchema>;

export type MapEdit =
	| { readonly ok: true; readonly library: Library }
	| { readonly ok: false; readonly problem: string };

/**
 * Applies `changes` in order, all or nothing: when one cannot apply, the map stays as it was
 * and the problem says which and why. Regions left without ideas go after each change. The
 * changes may not make ideas build on each other in a circle.
 */
export function editMap(
	library: Library,
	changes: readonly MapChange[],
	newId: () => string,
): MapEdit {
	try {
		const edited = changes.reduce(
			(current, next) => withoutEmptyRegions(apply(current, next, newId)),
			library,
		);
		// Reads can leave circles; only a new one is refused.
		const before = inCircles(library.units);
		const after = inCircles(edited.units);
		const circle = edited.units.filter(
			(unit) => after.has(unit.id) && !before.has(unit.id),
		);
		if (circle.length > 0) {
			refuse(
				`This would make ${circle.map((unit) => unit.title).join(", ")} build on each other in a circle.`,
			);
		}
		return { ok: true, library: edited };
	} catch (error) {
		if (error instanceof Refused) {
			return { ok: false, problem: error.message };
		}
		throw error;
	}
}
