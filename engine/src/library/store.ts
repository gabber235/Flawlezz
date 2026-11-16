import { rm } from "node:fs/promises";
import { join } from "node:path";
import {
	emptyLibrary,
	type Library,
	type MaterialId,
} from "@flawlezz/protocol";
import { readJson, writeFileAtomic } from "../files.ts";
import type { Section } from "./extract.ts";

/** Parts of the library added after its first version; a library saved before them lacks them. */
type LaterParts = "regions" | "knowledge" | "lessons" | "facts" | "teaching";

const fileExtension = /\.[a-z0-9]{1,8}$/;

const empty: SavedLibrary = { library: emptyLibrary, next: {} };

/** The library as any version saved it. */
export type StoredLibrary = Omit<Library, LaterParts> &
	Partial<Pick<Library, LaterParts>>;

/** What survives a restart: the library and, per material, the next section to read. */
export interface SavedLibrary {
	readonly library: StoredLibrary;
	readonly next: Readonly<Record<MaterialId, number>>;
}

/** Keeps the library and each material's original file and sections. */
export interface LibraryStore {
	load: () => Promise<SavedLibrary>;
	save: (saved: SavedLibrary) => Promise<void>;
	/** Keeps the original file and its sections. */
	put: (
		id: MaterialId,
		original: { readonly name: string; readonly bytes: Uint8Array },
		sections: readonly Section[],
	) => Promise<void>;
	sections: (id: MaterialId) => Promise<readonly Section[] | undefined>;
	remove: (id: MaterialId) => Promise<void>;
}

/**
 * The library in a folder: `library.json`, and per material a folder with the original file
 * and `sections.json`. Ids come from the engine, never from the learner, so they are safe as names.
 */
export function folderLibraryStore(dir: string): LibraryStore {
	const indexPath = join(dir, "library.json");
	const materialDir = (id: MaterialId) => join(dir, "materials", id);
	return {
		async load() {
			const saved = await readJson(indexPath);
			return saved && typeof saved === "object" && "library" in saved
				? (saved as SavedLibrary)
				: empty;
		},
		save: (saved) => writeFileAtomic(indexPath, JSON.stringify(saved)),
		async put(id, original, sections) {
			const extension =
				original.name.toLowerCase().match(fileExtension)?.[0] ?? "";
			await writeFileAtomic(
				join(materialDir(id), `original${extension}`),
				original.bytes,
			);
			await writeFileAtomic(
				join(materialDir(id), "sections.json"),
				JSON.stringify(sections),
			);
		},
		async sections(id) {
			const sections = await readJson(join(materialDir(id), "sections.json"));
			return Array.isArray(sections) ? (sections as Section[]) : undefined;
		},
		remove: (id) => rm(materialDir(id), { recursive: true, force: true }),
	};
}

/** A library kept in memory, for tests. */
export function memoryLibraryStore(
	initial: SavedLibrary = empty,
): LibraryStore & {
	readonly saved: () => SavedLibrary;
	readonly files: Map<MaterialId, readonly Section[]>;
} {
	let saved = initial;
	const files = new Map<MaterialId, readonly Section[]>();
	return {
		saved: () => saved,
		files,
		load: async () => saved,
		save: (next) => {
			saved = next;
			return Promise.resolve();
		},
		put: (id, _original, sections) => {
			files.set(id, sections);
			return Promise.resolve();
		},
		sections: async (id) => files.get(id),
		remove: (id) => {
			files.delete(id);
			return Promise.resolve();
		},
	};
}
