import { mkdtemp, mkdir, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createModels, fauxProvider, type RegisterFauxProviderOptions } from "@earendil-works/pi-ai";
import { createTutorModel } from "./model.ts";

/** A tutor model with scripted replies; `faux.setResponses` queues what it says next. */
export function scriptedModel(options?: RegisterFauxProviderOptions) {
  const faux = fauxProvider(options);
  const models = createModels();
  models.setProvider(faux.provider);
  return { faux, model: createTutorModel(models, faux.getModel(), "medium") };
}

/** A data folder holding one goal called "demo" with a text material. */
export async function demoDataDir(): Promise<string> {
  const data = await mkdtemp(join(tmpdir(), "flawlezz-"));
  const dir = join(data, "goals", "demo");
  await mkdir(dir, { recursive: true });
  const material = join(dir, "notes.txt");
  await writeFile(material, "Queues hold packets.\nDelay grows with the queue.\n");
  await writeFile(join(dir, "goal.yaml"), `title: Demo goal\nmaterials:\n  - ${material}\n`);
  return data;
}

/** Waits until `predicate` holds, failing the test rather than hanging when it never does. */
export async function until(predicate: () => boolean, ms = 2000): Promise<void> {
  const start = Date.now();
  while (!predicate()) {
    if (Date.now() - start > ms) throw new Error("condition not reached in time");
    await new Promise((r) => setTimeout(r, 5));
  }
}
