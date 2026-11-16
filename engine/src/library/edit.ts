import type { Knowledge, Library, Lesson, Region, Unit, UnitId } from "@flawlezz/protocol";
import Type, { type Static, type TSchema } from "typebox";
import { findRegion, findUnit, islandNamed, keyOf, regionFor, withoutEmptyRegions } from "./map.ts";

const title = (description: string) => Type.String({ minLength: 1, maxLength: 120, description });
const name = (description: string) => Type.String({ minLength: 1, maxLength: 80, description });
const change = <Op extends string, Fields extends Record<string, TSchema>>(op: Op, description: string, fields: Fields) =>
  Type.Object({ op: Type.Literal(op), ...fields }, { description });

/** One change to the map. Ideas, regions and islands are named the way the map shows them. */
export const MapChangeSchema = Type.Union([
  change("delete", "Take an idea away for good, with what you noted about it. It can come back only by being read or noted again.", { idea: title("The idea, on the map or set aside.") }),
  change("set-aside", "Take an idea off the map but keep it, with what you noted. Reading never brings it back.", { idea: title("The idea.") }),
  change("bring-back", "Put an idea that was set aside back on the map.", { idea: title("The idea that was set aside.") }),
  change("rename", "Give an idea a new title.", { idea: title("The idea."), to: title("Its new title.") }),
  change("describe", "Rewrite an idea's summary.", { idea: title("The idea."), summary: Type.String({ minLength: 1, maxLength: 600, description: "One or two sentences." }) }),
  change("merge", "Fold an idea into another: its sources, links, lessons and what you noted move over.", { idea: title("The idea that goes."), into: title("The idea that stays.") }),
  change("link", "Note that an idea builds on another.", { idea: title("The idea."), needs: title("The idea it builds on.") }),
  change("unlink", "Note that an idea does not build on another after all.", { idea: title("The idea."), needs: title("The idea it no longer builds on.") }),
  change("forget", "Drop what you noted about the learner on an idea, so it shows as not probed.", { idea: title("The idea.") }),
  change("move", "Put an idea in another region. A new region lands on the idea's island unless you name one.", {
    idea: title("The idea."),
    region: name("The region, existing or new."),
    island: Type.Optional(name("Only for a new region: the island it lies on.")),
  }),
  change("rename-region", "Give a region a new name.", { region: name("The region."), to: name("Its new name.") }),
  change("move-region", "Move a region, with its ideas, to another island, existing or new.", { region: name("The region."), island: name("The island.") }),
  change("merge-region", "Move every idea of a region into another region.", { region: name("The region that goes."), into: name("The region that stays.") }),
  change("rename-island", "Give an island a new name. An island's name that is already used joins the two islands.", { island: name("The island."), to: name("Its new name.") }),
]);

export type MapChange = Static<typeof MapChangeSchema>;

export type MapEdit = { readonly ok: true; readonly library: Library } | { readonly ok: false; readonly problem: string };

/** A change that cannot apply, in words the tutor can act on. */
class Refused extends Error {}

/**
 * Applies `changes` in order, all or nothing: when one cannot apply, the map stays as it was
 * and the problem says which and why. Regions left without ideas, on the map or set aside, go.
 */
export function editMap(library: Library, changes: readonly MapChange[], newId: () => string): MapEdit {
  try {
    return { ok: true, library: withoutEmptyRegions(changes.reduce((current, next) => apply(current, next, newId), library)) };
  } catch (error) {
    if (error instanceof Refused) return { ok: false, problem: error.message };
    throw error;
  }
}

function apply(library: Library, edit: MapChange, newId: () => string): Library {
  switch (edit.op) {
    case "delete": {
      const unit = findUnit(library.units, edit.idea) ?? findUnit(library.aside, edit.idea) ?? refuse(`No idea called "${edit.idea}" on the map or set aside.`);
      return dropIdea(library, unit.id);
    }
    case "set-aside": {
      const unit = idea(library, edit.idea);
      return { ...library, units: library.units.filter((u) => u.id !== unit.id), aside: [...library.aside, unit] };
    }
    case "bring-back": {
      const unit = findUnit(library.aside, edit.idea) ?? refuse(`No idea called "${edit.idea}" is set aside.`);
      return { ...library, aside: library.aside.filter((u) => u.id !== unit.id), units: [...library.units, unit] };
    }
    case "rename": {
      const unit = idea(library, edit.idea);
      const taken = findUnit([...library.units, ...library.aside], edit.to);
      if (taken && taken.id !== unit.id) refuse(`There is already an idea called "${taken.title}". Merge the two instead.`);
      return updateIdea(library, unit.id, { title: edit.to.trim() });
    }
    case "describe":
      return updateIdea(library, idea(library, edit.idea).id, { summary: edit.summary.trim() });
    case "merge":
      return mergeIdea(library, idea(library, edit.idea), idea(library, edit.into));
    case "link": {
      const unit = idea(library, edit.idea);
      const needed = idea(library, edit.needs);
      if (unit.id === needed.id) refuse(`"${unit.title}" cannot build on itself.`);
      if (buildsOn(library.units, needed.id, unit.id)) refuse(`${needed.title} already builds on ${unit.title}, so this would go round in a circle.`);
      return unit.needs.includes(needed.id) ? library : updateIdea(library, unit.id, { needs: [...unit.needs, needed.id] });
    }
    case "unlink": {
      const unit = idea(library, edit.idea);
      const needed = idea(library, edit.needs);
      return updateIdea(library, unit.id, { needs: unit.needs.filter((id) => id !== needed.id) });
    }
    case "forget": {
      const { [idea(library, edit.idea).id]: _forgotten, ...knowledge } = library.knowledge;
      return { ...library, knowledge };
    }
    case "move": {
      const unit = idea(library, edit.idea);
      // Every idea sits in a region that exists.
      const island = edit.island ?? library.regions.find((r) => r.id === unit.region)!.island;
      const placed = regionFor(library.regions, edit.region, island, newId);
      return updateIdea({ ...library, regions: placed.regions }, unit.id, { region: placed.region.id });
    }
    case "rename-region": {
      const area = region(library, edit.region);
      const taken = findRegion(library.regions, edit.to);
      if (taken && taken.id !== area.id) refuse(`There is already a region called "${taken.name}". Merge the two instead.`);
      return updateRegion(library, area, { name: edit.to.trim() });
    }
    case "move-region": {
      const area = region(library, edit.region);
      return updateRegion(library, area, { island: islandNamed(library.regions, edit.island) });
    }
    case "merge-region": {
      const gone = region(library, edit.region);
      const kept = region(library, edit.into);
      if (gone.id === kept.id) refuse(`"${gone.name}" cannot merge into itself.`);
      const move = (unit: Unit) => (unit.region === gone.id ? { ...unit, region: kept.id } : unit);
      return { ...library, units: library.units.map(move), aside: library.aside.map(move) };
    }
    case "rename-island": {
      const key = keyOf(edit.island);
      if (!library.regions.some((r) => keyOf(r.island) === key)) refuse(`No island called "${edit.island}". Islands: ${islands(library.regions)}.`);
      const to = islandNamed(library.regions.filter((r) => keyOf(r.island) !== key), edit.to);
      return { ...library, regions: library.regions.map((r) => (keyOf(r.island) === key ? { ...r, island: to } : r)) };
    }
  }
}

function refuse(problem: string): never {
  throw new Refused(problem);
}

/** The idea on the map with this title. */
function idea(library: Library, wanted: string): Unit {
  const unit = findUnit(library.units, wanted);
  if (unit) return unit;
  const aside = findUnit(library.aside, wanted);
  return refuse(aside ? `"${aside.title}" is set aside. Bring it back first.` : `No idea called "${wanted}" on the map.`);
}

function region(library: Library, wanted: string): Region {
  return findRegion(library.regions, wanted) ?? refuse(`No region called "${wanted}". Regions: ${library.regions.map((r) => r.name).join(", ")}.`);
}

const islands = (regions: readonly Region[]) => [...new Set(regions.map((r) => r.island))].join(", ");

/** Whether `from` builds on `on`, directly or through other ideas on the map. */
function buildsOn(units: readonly Unit[], from: UnitId, on: UnitId): boolean {
  const byId = new Map(units.map((unit) => [unit.id, unit]));
  const seen = new Set<UnitId>();
  const walk = (id: UnitId): boolean => {
    if (id === on) return true;
    if (seen.has(id)) return false;
    seen.add(id);
    return (byId.get(id)?.needs ?? []).some(walk);
  };
  return walk(from);
}

/** `update` applied to every idea, on the map and set aside. */
function eachIdea(library: Library, update: (unit: Unit) => Unit): Library {
  return { ...library, units: library.units.map(update), aside: library.aside.map(update) };
}

function updateIdea(library: Library, id: UnitId, fields: Partial<Pick<Unit, "title" | "summary" | "needs" | "region">>): Library {
  return eachIdea(library, (unit) => (unit.id === id ? { ...unit, ...fields } : unit));
}

function updateRegion(library: Library, target: Region, fields: Partial<Pick<Region, "name" | "island">>): Library {
  return { ...library, regions: library.regions.map((r) => (r.id === target.id ? { ...r, ...fields } : r)) };
}

/** The library without the idea `id`: gone from the map, the ideas set aside, every link, and what was noted. Lessons keep their own title. */
function dropIdea(library: Library, id: UnitId): Library {
  const { [id]: _dropped, ...knowledge } = library.knowledge;
  const unlinked = eachIdea(library, (unit) => (unit.needs.includes(id) ? { ...unit, needs: unit.needs.filter((need) => need !== id) } : unit));
  return { ...unlinked, knowledge, units: unlinked.units.filter((u) => u.id !== id), aside: unlinked.aside.filter((u) => u.id !== id) };
}

const strength: Record<Knowledge["state"], number> = { "not-yet": 0, partly: 1, knows: 2 };

/** `gone` folded into `kept`: sources and needs join, links and lessons point at `kept`, and the stronger knowledge (the newer when equal) stays. */
function mergeIdea(library: Library, gone: Unit, kept: Unit): Library {
  if (gone.id === kept.id) refuse(`"${gone.title}" cannot merge into itself.`);
  const from = [...kept.from, ...gone.from.filter((s) => !kept.from.some((k) => k.material === s.material && k.where === s.where))];
  const needs = [...new Set([...kept.needs, ...gone.needs])].filter((id) => id !== kept.id && id !== gone.id);
  const swap = (id: UnitId) => (id === gone.id ? kept.id : id);
  const relinked = eachIdea(library, (unit) => {
    if (unit.id === kept.id) return { ...unit, from, needs };
    return unit.needs.includes(gone.id) ? { ...unit, needs: [...new Set(unit.needs.map(swap))].filter((id) => id !== unit.id) } : unit;
  });

  const a = library.knowledge[kept.id];
  const b = library.knowledge[gone.id];
  const best = !a ? b : !b ? a : strength[b.state] > strength[a.state] || (strength[b.state] === strength[a.state] && b.at > a.at) ? b : a;
  const { [gone.id]: _gone, [kept.id]: _kept, ...others } = library.knowledge;
  const knowledge = best ? { ...others, [kept.id]: best } : others;

  const lessons = library.lessons.map((lesson): Lesson => {
    const idea = swap(lesson.idea);
    const status = lesson.status.kind === "finished" ? { ...lesson.status, learned: [...new Set(lesson.status.learned.map(swap))] } : lesson.status;
    return { ...lesson, idea, status };
  });
  return { ...relinked, knowledge, lessons, units: relinked.units.filter((u) => u.id !== gone.id) };
}
