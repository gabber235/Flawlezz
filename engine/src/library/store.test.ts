import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { mkdir, mkdtemp, readdir, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { emptyLibrary, materialId, regionId, unitId } from "@flawlezz/protocol";
import type { Section } from "./extract.ts";
import {
	folderLibraryStore,
	memoryLibraryStore,
	type SavedLibrary,
} from "./store.ts";

let dir: string;
beforeEach(async () => {
	dir = await mkdtemp(join(tmpdir(), "flawlezz-library-"));
});
afterEach(async () => {
	await rm(dir, { recursive: true, force: true });
});

const m1 = materialId("m1");
const m2 = materialId("m2");
const sections: Section[] = [
	{ where: "Pages 1 to 3", text: 'Kansrekening 统计 🙂 says "hi"' },
	{ where: "The picture", image: { data: "AQID", mimeType: "image/png" } },
];
const original = (name: string) => ({
	name,
	bytes: new Uint8Array([0, 255, 1]),
});

const saved: SavedLibrary = {
	library: {
		...emptyLibrary,
		materials: [
			{
				id: m1,
				name: "Ελληνικά & 统计.pdf",
				kind: "pdf",
				extent: "3 pages",
				reading: { status: "reading", at: "Page 2", done: 1, total: 3 },
				cost: 0.5,
			},
		],
		units: [
			{
				id: unitId("u1"),
				title: "Le théorème",
				summary: "🙂",
				region: regionId("r1"),
				needs: [],
				from: [{ material: m1, where: "Pages 1 to 3" }],
			},
		],
		regions: [{ id: regionId("r1"), name: "Basics", island: "Maths" }],
	},
	next: { [m1]: 1 },
};

describe("folderLibraryStore", () => {
	test("a new folder has the empty library", async () => {
		expect(await folderLibraryStore(join(dir, "not-yet")).load()).toEqual({
			library: emptyLibrary,
			next: {},
		});
	});

	test("the library survives a save and a fresh store", async () => {
		await folderLibraryStore(dir).save(saved);
		expect(await folderLibraryStore(dir).load()).toEqual(saved);
	});

	test("a later save replaces the earlier one and leaves no temporary files", async () => {
		const store = folderLibraryStore(dir);
		await store.save(saved);
		await store.save({ ...saved, next: { [m1]: 2 } });
		expect((await store.load()).next).toEqual({ [m1]: 2 });
		expect(await readdir(dir)).toEqual(["library.json"]);
	});

	test.each([
		["unreadable JSON", "{ not json"],
		["an empty file", ""],
		["JSON without a library", '{"materials": []}'],
		["a JSON array", "[1, 2]"],
		["JSON null", "null"],
		["a JSON string", '"library"'],
	])("a library file with %s starts fresh", async (_name, content) => {
		await writeFile(join(dir, "library.json"), content);
		expect(await folderLibraryStore(dir).load()).toEqual({
			library: emptyLibrary,
			next: {},
		});
	});

	test("a material keeps its original file and sections, apart from the others", async () => {
		const store = folderLibraryStore(dir);
		await store.put(m1, original("book.PDF"), sections);
		await store.put(m2, original("notes.md"), []);
		expect(await store.sections(m1)).toEqual(sections);
		expect(await store.sections(m2)).toEqual([]);
		expect(
			await Bun.file(join(dir, "materials", "m1", "original.pdf")).bytes(),
		).toEqual(new Uint8Array([0, 255, 1]));
	});

	test.each([
		["a path that climbs out", "../../../evil.sh", "original.sh"],
		["an absolute path", "/etc/passwd", "original"],
		["no extension", "README", "original"],
		["a trailing dot", "notes.", "original"],
		["a long extension", "a.verylongext", "original"],
		["two extensions", "data.tar.GZ", "original.gz"],
		["a unicode extension", "notes.统计", "original"],
		["a hidden file", ".bashrc", "original.bashrc"],
		["a slash in the extension", "a.b/c", "original"],
		["a null byte", "a\0.pdf", "original.pdf"],
	])(
		"a name with %s is kept inside the material's folder",
		async (_name, name, file) => {
			const store = folderLibraryStore(dir);
			await store.put(m1, original(name), sections);
			const kept = await readdir(join(dir, "materials", "m1"));
			expect(kept).toHaveLength(2);
			expect(kept).toEqual(expect.arrayContaining([file, "sections.json"]));
			expect(await readdir(dir)).toEqual(["materials"]);
		},
	);

	test("putting a material again replaces its sections", async () => {
		const store = folderLibraryStore(dir);
		await store.put(m1, original("a.md"), sections);
		await store.put(m1, original("a.md"), [
			{ where: "The notes", text: "new" },
		]);
		expect(await store.sections(m1)).toEqual([
			{ where: "The notes", text: "new" },
		]);
	});

	test("sections are missing for unknown material and for an unreadable file", async () => {
		const store = folderLibraryStore(dir);
		expect(await store.sections(m1)).toBeUndefined();
		await mkdir(join(dir, "materials", "m2"), { recursive: true });
		await writeFile(join(dir, "materials", "m2", "sections.json"), "{oops");
		expect(await store.sections(m2)).toBeUndefined();
		await writeFile(join(dir, "materials", "m2", "sections.json"), "{}");
		expect(await store.sections(m2)).toBeUndefined();
	});

	test("removing a material deletes only its folder, and removing it twice is fine", async () => {
		const store = folderLibraryStore(dir);
		await store.save(saved);
		await store.put(m1, original("a.pdf"), sections);
		await store.put(m2, original("b.pdf"), sections);
		await store.remove(m1);
		await store.remove(m1);
		expect(await store.sections(m1)).toBeUndefined();
		expect(await store.sections(m2)).toEqual(sections);
		expect(await store.load()).toEqual(saved);
	});
});

describe("memoryLibraryStore", () => {
	test("keeps what was saved and put, and forgets removed material", async () => {
		const store = memoryLibraryStore();
		expect(await store.load()).toEqual({ library: emptyLibrary, next: {} });
		await store.save(saved);
		await store.put(m1, original("a.pdf"), sections);
		expect(await store.load()).toEqual(saved);
		expect(store.saved()).toEqual(saved);
		expect(await store.sections(m1)).toEqual(sections);
		await store.remove(m1);
		expect(await store.sections(m1)).toBeUndefined();
	});
});
