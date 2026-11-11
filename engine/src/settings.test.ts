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
    await fileSettings(path).write({ ai: { provider: "anthropic", model: "claude-sonnet-5-5" } });
    expect(await fileSettings(path).read()).toEqual({ ai: { provider: "anthropic", model: "claude-sonnet-5-5" } });
  });

  test("an unreadable file reads as empty", async () => {
    const path = await settingsPath();
    await fileSettings(path).write({});
    await writeFile(path, "{ not json");
    expect(await fileSettings(path).read()).toEqual({});
  });
});
