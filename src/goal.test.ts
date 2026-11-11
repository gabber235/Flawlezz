import { describe, expect, test } from "bun:test";
import { readFile, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { GoalNotFound, listGoals, openGoal } from "./goal.ts";
import { demoDataDir } from "./test-support.ts";

// The smallest PDF with two pages of text that a PDF reader accepts.
function twoPagePdf(): string {
  const page = (n: number, content: number) => `${n} 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]/Contents ${content} 0 R/Resources<</Font<</F1 3 0 R>>>>>>endobj\n`;
  const stream = (n: number, text: string) => {
    const body = `BT /F1 12 Tf 10 100 Td (${text}) Tj ET`;
    return `${n} 0 obj<</Length ${body.length}>>stream\n${body}\nendstream endobj\n`;
  };
  return `%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[4 0 R 5 0 R]/Count 2>>endobj\n3 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\n${page(4, 6)}${page(5, 7)}${stream(6, "first page")}${stream(7, "second page")}trailer<</Root 1 0 R/Size 8>>\n%%EOF\n`;
}

describe("goal", () => {
  test("lists goals with their titles", async () => {
    expect(await listGoals(await demoDataDir())).toEqual([{ id: "demo", title: "Demo goal" }]);
  });

  test("rejects unknown goals and ids that leave the data folder", async () => {
    const data = await demoDataDir();
    expect(openGoal(data, "missing")).rejects.toBeInstanceOf(GoalNotFound);
    expect(openGoal(data, "../demo")).rejects.toBeInstanceOf(GoalNotFound);
  });

  test("reads a listed text material and refuses anything else", async () => {
    const goal = await openGoal(await demoDataDir(), "demo");
    expect(goal.materials()).toEqual(["notes.txt"]);
    expect(await goal.readMaterial("notes.txt")).toContain("Queues hold packets.");
    expect(goal.readMaterial("/etc/passwd")).rejects.toThrow("no material");
  });

  test("reads PDF pages by range and says how many there are", async () => {
    const data = await demoDataDir();
    const pdf = join(data, "goals", "demo", "paper.pdf");
    await writeFile(pdf, twoPagePdf(), "latin1");
    await writeFile(join(data, "goals", "demo", "goal.yaml"), `title: Demo goal\nmaterials:\n  - ${pdf}\n`);
    const goal = await openGoal(data, "demo");
    const second = await goal.readMaterial("paper.pdf", { fromPage: 2, toPage: 2 });
    expect(second).toContain("second page");
    expect(second).not.toContain("first page");
    expect(second).toContain("of 2");
  });

  test("notes start empty and survive a reopen", async () => {
    const data = await demoDataDir();
    const goal = await openGoal(data, "demo");
    expect(await goal.readNote("knowledge")).toBe("");
    await goal.writeNote("knowledge", "concepts: {}\n");
    expect(await (await openGoal(data, "demo")).readNote("knowledge")).toBe("concepts: {}\n");
  });

  test("invalid YAML is refused and leaves the note untouched", async () => {
    const data = await demoDataDir();
    const goal = await openGoal(data, "demo");
    await goal.writeNote("map", "units: []\n");
    expect(goal.writeNote("map", "units: [")).rejects.toThrow();
    expect(await readFile(join(data, "goals", "demo", "map.yaml"), "utf8")).toBe("units: []\n");
  });
});
