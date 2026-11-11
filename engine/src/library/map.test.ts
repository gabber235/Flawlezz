import { describe, expect, test } from "bun:test";
import { materialId, type UnitSource } from "@flawlezz/protocol";
import { mergeIdeas } from "./map.ts";

const ids = () => {
  let next = 0;
  return () => `u${++next}`;
};
const at = (where: string): UnitSource => ({ material: materialId("book"), where });
const idea = (title: string, needs: string[] = [], topic = "Testing") => ({ title, summary: `About ${title}.`, topic, needs });

describe("mergeIdeas", () => {
  test("adds new ideas with where they were read and what they build on", () => {
    const units = mergeIdeas([], [idea("Test oracles", ["Unit tests"]), idea("Unit tests")], at("Pages 1 to 4"), ids());
    expect(units as unknown).toEqual([
      { id: "u1", title: "Test oracles", summary: "About Test oracles.", topic: "Testing", needs: ["u2"], from: [at("Pages 1 to 4")] },
      { id: "u2", title: "Unit tests", summary: "About Unit tests.", topic: "Testing", needs: [], from: [at("Pages 1 to 4")] },
    ]);
  });

  test("an idea read again merges by title and gains the new source", () => {
    const newId = ids();
    const first = mergeIdeas([], [idea("Unit tests")], at("Pages 1 to 4"), newId);
    const second = mergeIdeas(first, [idea("unit  tests!"), idea("Mutation testing", ["Unit Tests"])], at("Pages 5 to 9"), newId);
    expect(second.map((u) => [u.title, u.from.map((s) => s.where), u.needs])).toEqual([
      ["Unit tests", ["Pages 1 to 4", "Pages 5 to 9"], []],
      ["Mutation testing", ["Pages 5 to 9"], ["u1"]],
    ]);
  });

  test("topics merge regardless of case, and unknown or self needs are dropped", () => {
    const units = mergeIdeas([], [idea("A", ["A", "Nowhere"], "Software testing"), idea("B", [], "software Testing")], at("Page 1"), ids());
    expect(units.map((u) => [u.topic, u.needs])).toEqual([
      ["Software testing", []],
      ["Software testing", []],
    ]);
  });

  test("leaves the input untouched", () => {
    const before = mergeIdeas([], [idea("A")], at("Page 1"), ids());
    const snapshot = structuredClone(before);
    mergeIdeas(before, [idea("A"), idea("B", ["A"])], at("Page 2"), ids());
    expect(before).toEqual(snapshot);
  });
});
