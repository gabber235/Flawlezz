import { describe, expect, test } from "bun:test";
import { materialId, regionId, unitId } from "./ids.ts";
import { emptyLibrary, type Library, onMap, type Unit } from "./library.ts";

const unit = (id: string, aside?: true): Unit => ({
	id: unitId(id),
	title: id,
	summary: "",
	region: regionId("r"),
	needs: [],
	from: [],
	...(aside ? { aside } : {}),
});

describe("onMap", () => {
	test("leaves out only the ideas set aside, in order", () => {
		const units = [unit("a"), unit("b", true), unit("c"), unit("d", true)];
		expect(onMap(units).map((u) => u.id)).toEqual([unitId("a"), unitId("c")]);
	});

	test("an empty map and a map all set aside have nothing on it", () => {
		expect(onMap([])).toEqual([]);
		expect(onMap([unit("a", true)])).toEqual([]);
	});

	test("an idea whose aside was dropped on the wire is back on the map", () => {
		const [sent] = JSON.parse(
			JSON.stringify([{ ...unit("a"), aside: undefined }]),
		) as Unit[];
		expect(onMap(sent ? [sent] : [])).toHaveLength(1);
	});
});

describe("library", () => {
	test("the empty library has every part, empty", () => {
		expect(emptyLibrary).toEqual({
			materials: [],
			units: [],
			regions: [],
			knowledge: {},
			lessons: [],
			facts: [],
			teaching: [],
		});
	});

	test("a full library survives the wire unchanged", () => {
		const library: Library = {
			materials: [
				{
					id: materialId("m"),
					name: "Statistiek ü 统计.pdf",
					kind: "pdf",
					extent: "17 pages",
					reading: { status: "stopped", problem: "x", done: 1, total: 2 },
					cost: 0.0123,
				},
			],
			units: [
				{
					...unit("u"),
					from: [{ material: materialId("m"), where: "Page 1" }],
				},
				unit("v", true),
			],
			regions: [{ id: regionId("r"), name: "Sampling", island: "Statistics" }],
			knowledge: {
				[unitId("u")]: { state: "partly", evidence: "said so", at: 1 },
			},
			lessons: [],
			facts: [],
			teaching: [],
		};
		expect(JSON.parse(JSON.stringify(library))).toEqual(library);
	});
});
