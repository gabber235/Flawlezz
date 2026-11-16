import { describe, expect, test } from "bun:test";
import { conversationId, emptyLibrary, lessonId, materialId, regionId, unitId, type Library, type Region, type Unit } from "@flawlezz/protocol";
import { editMap, type MapChange } from "./edit.ts";

const ids = () => {
  let next = 0;
  return () => `new${++next}`;
};

const regions: Region[] = [
  { id: regionId("queues"), name: "Starlink queues", island: "Networking" },
  { id: regionId("tcp"), name: "TCP over Starlink", island: "Networking" },
  { id: regionId("stats"), name: "Inferential statistics", island: "Statistics" },
];
const unit = (id: string, region: string, needs: string[] = [], from = 1): Unit => ({
  id: unitId(id),
  title: id,
  summary: `About ${id}.`,
  region: regionId(region),
  needs: needs.map(unitId),
  from: from ? [{ material: materialId("paper"), where: `Page ${from}` }] : [],
});

/** AQM <- Head-drop <- BBR; Standard error on its own island. */
const library: Library = {
  ...emptyLibrary,
  regions,
  units: [unit("AQM", "queues"), unit("Head-drop", "queues", ["AQM"], 2), unit("BBR", "tcp", ["Head-drop"], 3), unit("Standard error", "stats")],
  knowledge: {
    [unitId("AQM")]: { state: "partly", evidence: "Knew queues drop.", at: 1 },
    [unitId("Head-drop")]: { state: "knows", evidence: "Explained head-drop.", at: 2 },
  },
  lessons: [{ id: lessonId("l1"), conversation: conversationId("lesson-l1"), title: "Head-drop", idea: unitId("Head-drop"), why: "", minutes: 15, status: { kind: "finished", learned: [unitId("Head-drop")], summary: "" }, startedAt: 0 }],
};

function edited(changes: MapChange[], from = library): Library {
  const result = editMap(from, changes, ids());
  if (!result.ok) throw new Error(result.problem);
  return result.library;
}
const titles = (l: Library) => l.units.map((u) => u.title);
const byTitle = (l: Library, title: string) => [...l.units, ...l.aside].find((u) => u.title === title)!;
const regionName = (l: Library, title: string) => l.regions.find((r) => r.id === byTitle(l, title).region)!.name;
const islandOf = (l: Library, title: string) => l.regions.find((r) => r.id === byTitle(l, title).region)!.island;

describe("editMap", () => {
  test("delete takes an idea away for good, with its links and what was noted", () => {
    const after = edited([{ op: "delete", idea: "head-drop" }]);
    expect(titles(after)).toEqual(["AQM", "BBR", "Standard error"]);
    expect(byTitle(after, "BBR").needs).toEqual([]);
    expect(after.knowledge[unitId("Head-drop")]).toBeUndefined();
  });

  test("set aside takes an idea off the map but keeps it, its links and its knowledge; bring back restores it", () => {
    const aside = edited([{ op: "set-aside", idea: "Head-drop" }]);
    expect(titles(aside)).toEqual(["AQM", "BBR", "Standard error"]);
    expect(aside.aside.map((u) => u.title)).toEqual(["Head-drop"]);
    expect(byTitle(aside, "BBR").needs).toEqual([unitId("Head-drop")]);
    expect(aside.knowledge[unitId("Head-drop")]?.state).toBe("knows");

    const back = edited([{ op: "bring-back", idea: "head-drop" }], aside);
    expect(titles(back)).toEqual(["AQM", "BBR", "Standard error", "Head-drop"]);
    expect(back.aside).toEqual([]);
  });

  test("an idea set aside can still be deleted for good", () => {
    const aside = edited([{ op: "set-aside", idea: "Head-drop" }]);
    const after = edited([{ op: "delete", idea: "Head-drop" }], aside);
    expect(after.aside).toEqual([]);
    expect(byTitle(after, "BBR").needs).toEqual([]);
  });

  test("rename and describe change an idea in place", () => {
    const after = edited([
      { op: "rename", idea: "AQM", to: "Active queue management" },
      { op: "describe", idea: "Active queue management", summary: "Dropping packets on purpose." },
    ]);
    expect(byTitle(after, "Active queue management")).toMatchObject({ id: unitId("AQM"), summary: "Dropping packets on purpose." });
  });

  test("merge folds one idea into another: sources, links, lessons and the stronger knowledge carry over", () => {
    const after = edited([{ op: "merge", idea: "Head-drop", into: "AQM" }]);
    expect(titles(after)).toEqual(["AQM", "BBR", "Standard error"]);
    const aqm = byTitle(after, "AQM");
    expect(aqm.from.map((s) => s.where)).toEqual(["Page 1", "Page 2"]);
    expect(aqm.needs).toEqual([]);
    expect(byTitle(after, "BBR").needs).toEqual([unitId("AQM")]);
    expect(after.knowledge[unitId("AQM")]?.state).toBe("knows");
    expect(after.knowledge[unitId("Head-drop")]).toBeUndefined();
    expect(after.lessons[0]).toMatchObject({ idea: unitId("AQM"), status: { learned: [unitId("AQM")] } });
  });

  test("link and unlink change what an idea builds on", () => {
    const after = edited([
      { op: "link", idea: "BBR", needs: "AQM" },
      { op: "unlink", idea: "BBR", needs: "Head-drop" },
    ]);
    expect(byTitle(after, "BBR").needs).toEqual([unitId("AQM")]);
  });

  test("forget sets an idea back to not probed", () => {
    expect(edited([{ op: "forget", idea: "Head-drop" }]).knowledge[unitId("Head-drop")]).toBeUndefined();
  });

  test("move puts an idea in another region; a new region lands on the idea's island unless one is named", () => {
    const after = edited([
      { op: "move", idea: "BBR", region: "starlink QUEUES" },
      { op: "move", idea: "Head-drop", region: "Queue internals" },
      { op: "move", idea: "AQM", region: "Queueing theory", island: "Mathematics" },
    ]);
    expect(regionName(after, "BBR")).toBe("Starlink queues");
    expect([regionName(after, "Head-drop"), islandOf(after, "Head-drop")]).toEqual(["Queue internals", "Networking"]);
    expect([regionName(after, "AQM"), islandOf(after, "AQM")]).toEqual(["Queueing theory", "Mathematics"]);
    // TCP over Starlink lost its only idea, so it is gone.
    expect(after.regions.map((r) => r.name).sort()).toEqual(["Inferential statistics", "Queue internals", "Queueing theory", "Starlink queues"]);
  });

  test("regions rename, move to another island, and merge; islands rename", () => {
    const after = edited([
      { op: "rename-region", region: "Starlink queues", to: "Queue management" },
      { op: "move-region", region: "Inferential statistics", island: "Maths" },
      { op: "merge-region", region: "TCP over Starlink", into: "Queue management" },
      { op: "rename-island", island: "networking", to: "Satellite networking" },
    ]);
    expect(after.regions).toEqual([
      { id: regionId("queues"), name: "Queue management", island: "Satellite networking" },
      { id: regionId("stats"), name: "Inferential statistics", island: "Maths" },
    ]);
    expect(byTitle(after, "BBR").region).toBe(regionId("queues"));
  });

  test("a region whose ideas are all set aside stays, so they can come back to it", () => {
    const after = edited([{ op: "set-aside", idea: "BBR" }]);
    expect(after.regions.some((r) => r.name === "TCP over Starlink")).toBe(true);
  });

  test("changes apply all or nothing: one that cannot apply leaves the map as it was and says why", () => {
    const problems: [MapChange[], string][] = [
      [[{ op: "rename", idea: "AQM", to: "Fine" }, { op: "delete", idea: "Nowhere" }], 'No idea called "Nowhere"'],
      [[{ op: "bring-back", idea: "AQM" }], 'No idea called "AQM" is set aside'],
      [[{ op: "rename", idea: "AQM", to: "head-drop" }], 'There is already an idea called "Head-drop"'],
      [[{ op: "merge", idea: "AQM", into: "AQM" }], "into itself"],
      [[{ op: "link", idea: "AQM", needs: "BBR" }], "BBR already builds on AQM"],
      [[{ op: "link", idea: "AQM", needs: "AQM" }], "itself"],
      [[{ op: "rename-region", region: "Starlink queues", to: "tcp over starlink" }], 'There is already a region called "TCP over Starlink"'],
      [[{ op: "move-region", region: "Nowhere", island: "X" }], 'No region called "Nowhere"'],
      [[{ op: "rename-island", island: "Nowhere", to: "X" }], 'No island called "Nowhere"'],
    ];
    for (const [changes, problem] of problems) {
      const result = editMap(library, changes, ids());
      expect(result.ok).toBe(false);
      if (!result.ok) expect(result.problem).toContain(problem);
    }
  });

  test("leaves the input untouched", () => {
    const snapshot = structuredClone(library);
    edited([{ op: "merge", idea: "Head-drop", into: "AQM" }, { op: "rename-island", island: "Networking", to: "Nets" }, { op: "set-aside", idea: "BBR" }]);
    expect(library).toEqual(snapshot);
  });
});
