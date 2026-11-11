import { mkdir, readdir, readFile, rename, writeFile } from "node:fs/promises";
import { basename, isAbsolute, join } from "node:path";
import { extractText, getDocumentProxy } from "unpdf";
import { parse } from "yaml";

export class GoalNotFound extends Error {}

export type GoalSummary = { id: string; title: string };
export type Note = "map" | "knowledge";
export type PageRange = { fromPage?: number; toPage?: number };

const GOAL_ID = /^[a-z0-9][a-z0-9-]*$/;
const MAX_PAGES_PER_READ = 30;
const MAX_TEXT_CHARS = 200_000;

function parseConfig(raw: string, dir: string): { title: string; materials: Map<string, string> } {
  const config = parse(raw) as { title?: unknown; materials?: unknown } | null;
  if (typeof config?.title !== "string") throw new Error(`${dir}/goal.yaml needs a title`);
  const list = config.materials ?? [];
  if (!Array.isArray(list) || !list.every((m) => typeof m === "string")) throw new Error(`${dir}/goal.yaml materials must be paths`);
  const materials = new Map<string, string>();
  for (const path of list as string[]) {
    const name = basename(path);
    if (materials.has(name)) throw new Error(`${dir}/goal.yaml lists two materials named ${name}`);
    materials.set(name, isAbsolute(path) ? path : join(dir, path));
  }
  return { title: config.title, materials };
}

/** One learning goal: a folder holding its materials list, map, memory and lessons. Owns writes to those notes. */
export class Goal {
  readonly lessonsDir: string;

  constructor(
    readonly id: string,
    readonly title: string,
    private readonly dir: string,
    private readonly materialPaths: Map<string, string>,
  ) {
    this.lessonsDir = join(dir, "lessons");
  }

  materials(): string[] {
    return [...this.materialPaths.keys()];
  }

  /** Returns text with a header stating the range read, so the reader knows what is left. */
  async readMaterial(name: string, range: PageRange = {}): Promise<string> {
    const path = this.materialPaths.get(name);
    if (!path) throw new Error(`no material named "${name}"`);
    if (!name.toLowerCase().endsWith(".pdf")) {
      const text = await readFile(path, "utf8");
      return text.length > MAX_TEXT_CHARS ? `${text.slice(0, MAX_TEXT_CHARS)}\n[cut off at ${MAX_TEXT_CHARS} characters]` : text;
    }
    const pdf = await getDocumentProxy(new Uint8Array(await readFile(path)));
    const { totalPages, text } = await extractText(pdf, { mergePages: false });
    const from = Math.max(1, range.fromPage ?? 1);
    const to = Math.min(totalPages, range.toPage ?? totalPages, from + MAX_PAGES_PER_READ - 1);
    const pages = text.slice(from - 1, to).map((page, i) => `--- page ${from + i} ---\n${page}`);
    return [`[pages ${from} to ${to} of ${totalPages}]`, ...pages].join("\n");
  }

  async readNote(note: Note): Promise<string> {
    return readFile(this.notePath(note), "utf8").catch((e: NodeJS.ErrnoException) => {
      if (e.code === "ENOENT") return "";
      throw e;
    });
  }

  /** Replaces a note atomically. Throws, leaving the old note, when the content is not valid YAML. */
  async writeNote(note: Note, content: string): Promise<void> {
    parse(content);
    await mkdir(this.dir, { recursive: true });
    const temp = `${this.notePath(note)}.tmp`;
    await writeFile(temp, content);
    await rename(temp, this.notePath(note));
  }

  private notePath(note: Note): string {
    return join(this.dir, `${note}.yaml`);
  }
}

export async function openGoal(dataDir: string, id: string): Promise<Goal> {
  if (!GOAL_ID.test(id)) throw new GoalNotFound(id);
  const dir = join(dataDir, "goals", id);
  const raw = await readFile(join(dir, "goal.yaml"), "utf8").catch(() => {
    throw new GoalNotFound(id);
  });
  const { title, materials } = parseConfig(raw, dir);
  return new Goal(id, title, dir, materials);
}

export async function listGoals(dataDir: string): Promise<GoalSummary[]> {
  const entries = await readdir(join(dataDir, "goals"), { withFileTypes: true }).catch(() => []);
  const goals = await Promise.all(entries.filter((e) => e.isDirectory()).map((e) => openGoal(dataDir, e.name).catch(() => null)));
  return goals.flatMap((g) => (g ? [{ id: g.id, title: g.title }] : []));
}
