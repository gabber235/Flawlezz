import { afterEach, describe, expect, test } from "bun:test";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileSettings } from "./settings.ts";

let folder: string | undefined;
afterEach(async () => {
  if (folder) await rm(folder, { recursive: true, force: true });
});

async function settingsPath() {
  folder = await mkdtemp(join(tmpdir(), "flawlezz-settings-"));
  return join(folder, "nested", "settings.json");
}

describe("fileSettings", () => {
  test("reads empty before anything was written", async () => {
    expect(await fileSettings(await settingsPath()).read()).toEqual({});
  });

  test("keeps what was written, creating the folder", async () => {
    const path = await settingsPath();
    const ai = { providers: ["anthropic"], model: { provider: "anthropic", id: "claude-sonnet-5-5" } };
    await fileSettings(path).write({ ai });
    expect(await fileSettings(path).read()).toEqual({ ai });
  });

  test("an unreadable file reads as empty", async () => {
    const path = await settingsPath();
    await fileSettings(path).write({});
    await writeFile(path, "{ not json");
    expect(await fileSettings(path).read()).toEqual({});
  });
});
