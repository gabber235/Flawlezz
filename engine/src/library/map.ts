import { unitId, type Unit, type UnitId, type UnitSource } from "@flawlezz/protocol";
import type { Idea } from "./reader.ts";

/** Titles match when they differ only in case, spacing or punctuation. */
const keyOf = (title: string) =>
  title
    .toLowerCase()
    .replace(/[^\p{L}\p{N}]+/gu, " ")
    .trim();

/** The idea on the map with this title, matched the same way reads merge. */
export function findUnit(units: readonly Unit[], title: string): Unit | undefined {
  const key = keyOf(title);
  return units.find((unit) => keyOf(unit.title) === key);
}

/**
 * Adds what one read found to the map. An idea whose title is already on the map adds its
 * source there instead of a copy; topics merge the same way. "Needs" resolve by title to ideas
 * on the map, old or new, and unknown titles are dropped. Returns a new array.
 */
export function mergeIdeas(units: readonly Unit[], ideas: readonly Idea[], source: UnitSource, newId: () => string): Unit[] {
  const merged = [...units];
  const byKey = new Map(merged.map((unit, index) => [keyOf(unit.title), index]));
  const topics = new Map(merged.map((unit) => [keyOf(unit.topic), unit.topic]));

  const indexes = ideas.map((idea) => {
    const key = keyOf(idea.title);
    const found = byKey.get(key);
    if (found !== undefined) {
      const unit = merged[found]!;
      const seen = unit.from.some((s) => s.material === source.material && s.where === source.where);
      if (!seen) merged[found] = { ...unit, from: [...unit.from, source] };
      return found;
    }
    const topic = topics.get(keyOf(idea.topic)) ?? idea.topic.trim();
    topics.set(keyOf(topic), topic);
    merged.push({ id: unitId(newId()), title: idea.title.trim(), summary: idea.summary.trim(), topic, needs: [], from: [source] });
    byKey.set(key, merged.length - 1);
    return merged.length - 1;
  });

  ideas.forEach((idea, position) => {
    const index = indexes[position]!;
    const unit = merged[index]!;
    const needs = new Set<UnitId>(unit.needs);
    for (const title of idea.needs) {
      const need = byKey.get(keyOf(title));
      if (need !== undefined && need !== index) needs.add(merged[need]!.id);
    }
    if (needs.size !== unit.needs.length) merged[index] = { ...unit, needs: [...needs] };
  });
  return merged;
}
