import { materialId, unitId, type Command, type CommandResult, type KnowledgeState, type Library, type Material, type MaterialId, type Reading } from "@flawlezz/protocol";
import type { TutorModel } from "../model.ts";
import { extract as defaultExtract, type IncomingFile } from "./extract.ts";
import { findUnit, mergeIdeas } from "./map.ts";
import { ReadFailure, readSection } from "./reader.ts";
import type { LibraryStore, SavedLibrary } from "./store.ts";

/** The model that reads, while one is connected. */
export interface Reader {
  readonly model: TutorModel;
  /** Whether the model accepts pictures. */
  readonly sees: boolean;
  /** Turns a provider's error into words for the learner. */
  readonly explain: (message: string) => string;
}

export type LibraryCommand = Extract<Command, { type: "retry-reading" | "remove-material" }>;
export type LibraryListener = (library: Library) => void;

export interface MaterialLibrary {
  readonly library: Library;
  /** Calls `listener` with the library now and after every change. Returns the unsubscribe function. */
  subscribe(listener: LibraryListener): () => void;
  /** Keeps a new file and queues it for reading. Throws a `MaterialProblem` for files it cannot read. */
  add(file: IncomingFile): Promise<Material>;
  execute(command: LibraryCommand): Promise<CommandResult>;
  /**
   * Records where the learner stands on an idea, found by title. An idea the map does not have
   * yet is added without a source, so the tutor can map what comes up in conversation.
   */
  noteKnowledge(note: KnowledgeNote): { readonly title: string; readonly added: boolean };
  /** Call when the connected model changes: reading pauses without one and resumes with one. */
  modelChanged(): void;
  /** Stops reading and waits for the last save, so the process can exit cleanly. */
  close(): Promise<void>;
}

export interface KnowledgeNote {
  readonly idea: string;
  readonly state: KnowledgeState;
  readonly evidence: string;
  /** For an idea not on the map yet: the topic it belongs to. */
  readonly topic?: string;
}

export interface LibraryOptions {
  readonly store: LibraryStore;
  readonly reader: () => Reader | undefined;
  readonly newId?: () => string;
  readonly extract?: typeof defaultExtract;
}

/**
 * Owns the learner's material and the map read from it. Material is read in the background,
 * one piece at a time and section by section, saving after every section, so a restart or a
 * dropped connection resumes where it stopped instead of paying to read it again.
 */
export async function openLibrary({ store, reader, newId = () => crypto.randomUUID(), extract = defaultExtract }: LibraryOptions): Promise<MaterialLibrary> {
  const saved = await store.load();
  // A read cut off by a restart starts over at its saved section.
  let library: Library = {
    ...saved.library,
    // Libraries saved before knowledge existed have none.
    knowledge: saved.library.knowledge ?? {},
    materials: saved.library.materials.map((m) => (m.reading.status === "reading" ? { ...m, reading: { status: "waiting" } } : m)),
  };
  const next = new Map(Object.entries(saved.next) as [MaterialId, number][]);
  const listeners = new Set<LibraryListener>();
  let running: { readonly id: MaterialId; readonly controller: AbortController; readonly done: Promise<void> } | undefined;
  let saving = Promise.resolve();
  let closed = false;

  const change = (update: (current: Library) => Library) => {
    library = update(library);
    for (const listener of listeners) listener(library);
    const snapshot: SavedLibrary = { library, next: Object.fromEntries(next) };
    saving = saving.then(() => store.save(snapshot)).catch((error) => console.error("could not save the library:", error));
  };
  const updateMaterial = (id: MaterialId, update: (material: Material) => Material) =>
    change((current) => ({ ...current, materials: current.materials.map((m) => (m.id === id ? update(m) : m)) }));
  const setReading = (id: MaterialId, reading: Reading) => updateMaterial(id, (m) => ({ ...m, reading }));

  function pump(): void {
    if (running || closed) return;
    const material = library.materials.find((m) => m.reading.status === "waiting");
    const current = reader();
    if (!material || !current) return;
    const controller = new AbortController();
    const done = read(material.id, current, controller.signal).finally(() => {
      running = undefined;
      pump();
    });
    running = { id: material.id, controller, done };
  }

  async function read(id: MaterialId, { model, sees, explain }: Reader, signal: AbortSignal): Promise<void> {
    const sections = await store.sections(id);
    if (!sections) return setReading(id, { status: "stopped", problem: "The file for this material is missing. Add it again.", done: 0, total: 0 });
    const total = sections.length;
    for (let index = next.get(id) ?? 0; index < total; index++) {
      const section = sections[index]!;
      if (signal.aborted) return;
      setReading(id, { status: "reading", at: section.where, done: index, total });
      if (section.image && !sees) return setReading(id, { status: "stopped", problem: "The connected model can't see pictures. Pick one that can, then try again.", done: index, total });
      try {
        const known = library.units.map((unit) => unit.title);
        const { ideas, cost } = await readSection(model, section, known, signal);
        if (signal.aborted) return;
        next.set(id, index + 1);
        change((current) => ({
          ...current,
          materials: current.materials.map((m) => (m.id === id ? { ...m, cost: m.cost + cost } : m)),
          units: mergeIdeas(current.units, ideas, { material: id, where: section.where }, newId),
        }));
      } catch (error) {
        if (signal.aborted) return;
        if (!(error instanceof ReadFailure)) console.error("reading failed:", error);
        const problem = error instanceof ReadFailure ? explain(error.message) : "Reading stopped unexpectedly. Try again.";
        return setReading(id, { status: "stopped", problem, done: index, total });
      }
    }
    setReading(id, { status: "read" });
  }

  /** Stops the running read, if it is `id` or any when `id` is undefined, and waits for it to end. */
  async function stopReading(id?: MaterialId): Promise<void> {
    const current = running;
    if (!current || (id !== undefined && current.id !== id)) return;
    current.controller.abort();
    await current.done.catch(() => {});
  }

  queueMicrotask(pump);

  return {
    get library() {
      return library;
    },
    subscribe(listener) {
      listener(library);
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    async add(file) {
      const extracted = await extract(file);
      const id = materialId(newId());
      await store.put(id, file, extracted.sections);
      const material: Material = { id, name: file.name, kind: extracted.kind, extent: extracted.extent, reading: { status: "waiting" }, cost: 0 };
      change((current) => ({ ...current, materials: [...current.materials, material] }));
      pump();
      return material;
    },
    async execute(command) {
      const material = library.materials.find((m) => m.id === command.material);
      if (!material) return { ok: false, error: { code: "unknown-material", message: `no material "${command.material}"` } };
      switch (command.type) {
        case "retry-reading":
          if (material.reading.status === "stopped") setReading(material.id, { status: "waiting" });
          pump();
          return { ok: true };
        case "remove-material":
          await stopReading(material.id);
          next.delete(material.id);
          change((current) => removeMaterial(current, material.id));
          await store.remove(material.id).catch((error) => console.error("could not delete the material's files:", error));
          return { ok: true };
      }
    },
    noteKnowledge({ idea, state, evidence, topic }) {
      const existing = findUnit(library.units, idea);
      const unit = existing ?? { id: unitId(newId()), title: idea.trim(), summary: evidence.trim(), topic: topic?.trim() || "From our conversation", needs: [], from: [] };
      change((current) => ({
        ...current,
        units: existing ? current.units : [...current.units, unit],
        knowledge: { ...current.knowledge, [unit.id]: { state, evidence: evidence.trim(), at: Date.now() } },
      }));
      return { title: unit.title, added: !existing };
    },
    modelChanged() {
      if (reader()) return pump();
      const current = running;
      if (!current) return;
      void stopReading().then(() => setReading(current.id, { status: "waiting" }));
    },
    async close() {
      closed = true;
      await stopReading();
      await saving;
    },
  };
}

/** The library without a material: ideas read only from it go, others lose it as a source. */
function removeMaterial(library: Library, id: MaterialId): Library {
  const kept = library.units.flatMap((unit) => {
    const from = unit.from.filter((source) => source.material !== id);
    return from.length === 0 ? [] : [from.length === unit.from.length ? unit : { ...unit, from }];
  });
  const ids = new Set(kept.map((unit) => unit.id));
  return {
    knowledge: Object.fromEntries(Object.entries(library.knowledge).filter(([unit]) => ids.has(unit as never))),
    materials: library.materials.filter((m) => m.id !== id),
    units: kept.map((unit) => (unit.needs.every((need) => ids.has(need)) ? unit : { ...unit, needs: unit.needs.filter((need) => ids.has(need)) })),
  };
}
