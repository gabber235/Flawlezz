import { describe, expect, test } from "bun:test";
import { openGoal } from "../goal.ts";
import { demoDataDir } from "../test-support.ts";
import { tutorTools } from "./tools.ts";

async function tools() {
  const goal = await openGoal(await demoDataDir(), "demo");
  const byName = Object.fromEntries(tutorTools(goal).map((t) => [t.definition.name, t]));
  return { goal, byName };
}

describe("tutor tools", () => {
  test("lists and reads material", async () => {
    const { byName } = await tools();
    expect(await byName.list_materials!.run({})).toContain("notes.txt");
    expect(await byName.read_material!.run({ name: "notes.txt" })).toContain("Queues hold packets.");
  });

  test("writes and reads the map and the memory", async () => {
    const { byName, goal } = await tools();
    await byName.write_notes!.run({ file: "knowledge", content: "concepts: {}\n" });
    expect(await goal.readNote("knowledge")).toBe("concepts: {}\n");
    expect(await byName.read_notes!.run({ file: "knowledge" })).toBe("concepts: {}\n");
  });

  test("tells the real local time with its offset", async () => {
    const { byName } = await tools();
    expect(await byName.get_time!.run({})).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}[+-]\d{2}:\d{2}$/);
  });
});
