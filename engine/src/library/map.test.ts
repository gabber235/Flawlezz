import { describe, expect, test } from "bun:test";
import {
	type Library,
	materialId,
	regionId,
	type Unit,
	type UnitSource,
	unitId,
} from "@flawlezz/protocol";
import { defined } from "../test-support.ts";
import {
	findRegion,
	findUnit,
	keyOf,
	type MapPart,
	mergeIdeas,
	placeIn,
	upgradeMap,
	withoutEmptyRegions,
} from "./map.ts";

const ids = () => {
	let next = 0;
	return () => `u${++next}`;
};
const at = (where: string): UnitSource => ({
	material: materialId("book"),
	where,
});
const idea = (
	title: string,
	needs: string[] = [],
	region = "Testing",
	island = "Software",
) => ({ title, summary: `About ${title}.`, region, island, needs });
const empty: MapPart = { units: [], regions: [] };
const regionOf = (map: MapPart, unit: Unit) =>
	defined(map.regions.find((r) => r.id === unit.region));

describe("mergeIdeas", () => {
	test("adds new ideas with where they were read, what they build on, and their region on an island", () => {
		const map = mergeIdeas(
			empty,
			[idea("Test oracles", ["Unit tests"]), idea("Unit tests")],
			at("Pages 1 to 4"),
			ids(),
		);
		expect(map.regions as unknown).toEqual([
			{ id: "u1", name: "Testing", island: "Software" },
		]);
		expect(map.units as unknown).toEqual([
			{
				id: "u2",
				title: "Test oracles",
				summary: "About Test oracles.",
				region: "u1",
				needs: ["u3"],
				from: [at("Pages 1 to 4")],
			},
			{
				id: "u3",
				title: "Unit tests",
				summary: "About Unit tests.",
				region: "u1",
				needs: [],
				from: [at("Pages 1 to 4")],
			},
		]);
	});

	test("an idea read again merges by title and gains the new source", () => {
		const newId = ids();
		const first = mergeIdeas(
			empty,
			[idea("Unit tests")],
			at("Pages 1 to 4"),
			newId,
		);
		const second = mergeIdeas(
			first,
			[idea("unit  tests!"), idea("Mutation testing", ["Unit Tests"])],
			at("Pages 5 to 9"),
			newId,
		);
		expect(
			second.units.map((u) => [u.title, u.from.map((s) => s.where), u.needs]),
		).toEqual([
			["Unit tests", ["Pages 1 to 4", "Pages 5 to 9"], []],
			["Mutation testing", ["Pages 5 to 9"], ["u2"]],
		]);
	});

	test("regions and islands merge regardless of case, and unknown or self needs are dropped", () => {
		const newId = ids();
		const first = mergeIdeas(
			empty,
			[idea("A", ["A", "Nowhere"], "Software testing", "Computing")],
			at("Page 1"),
			newId,
		);
		const map = mergeIdeas(
			first,
			[
				idea("B", [], "software Testing", "COMPUTING"),
				idea("C", [], "Compilers", "computing"),
			],
			at("Page 2"),
			newId,
		);
		expect(
			map.units.map((u) => [
				u.title,
				regionOf(map, u).name,
				regionOf(map, u).island,
				u.needs,
			]),
		).toEqual([
			["A", "Software testing", "Computing", []],
			["B", "Software testing", "Computing", []],
			["C", "Compilers", "Computing", []],
		]);
		expect(map.regions).toHaveLength(2);
	});

	test("a region of the same name on another island is a region of its own", () => {
		const newId = ids();
		const first = mergeIdeas(
			empty,
			[idea("Means", [], "Basics", "Statistics")],
			at("Page 1"),
			newId,
		);
		const map = mergeIdeas(
			first,
			[idea("Packets", [], "Basics", "Networking")],
			at("Page 2"),
			newId,
		);
		expect(
			map.units.map((u) => [
				u.title,
				regionOf(map, u).name,
				regionOf(map, u).island,
			]),
		).toEqual([
			["Means", "Basics", "Statistics"],
			["Packets", "Basics", "Networking"],
		]);
	});

	test("an idea the learner set aside stays aside when read again, and gains the source there", () => {
		const newId = ids();
		const first = mergeIdeas(empty, [idea("Unit tests")], at("Page 1"), newId);
		const asideMap: MapPart = {
			...first,
			units: first.units.map((u) => ({ ...u, aside: true as const })),
		};
		const map = mergeIdeas(
			asideMap,
			[idea("Unit tests"), idea("Mutation testing", ["Unit tests"])],
			at("Page 2"),
			newId,
		);
		expect(
			map.units.map((u) => [
				u.title,
				u.aside ?? false,
				u.from.map((s) => s.where),
				u.needs,
			]),
		).toEqual([
			["Unit tests", true, ["Page 1", "Page 2"], []],
			["Mutation testing", false, ["Page 2"], [unitId("u2")]],
		]);
	});

	test("leaves the input untouched", () => {
		const before = mergeIdeas(empty, [idea("A")], at("Page 1"), ids());
		const snapshot = structuredClone(before);
		mergeIdeas(before, [idea("A"), idea("B", ["A"])], at("Page 2"), ids());
		expect(before).toEqual(snapshot);
	});
});

describe("upgradeMap", () => {
	test("a library saved with topics gets one region per topic, each on an island of the same name", () => {
		const old = {
			materials: [],
			units: [
				{
					id: unitId("a"),
					title: "A",
					summary: "",
					topic: "Testing",
					needs: [],
					from: [],
				},
				{
					id: unitId("b"),
					title: "B",
					summary: "",
					topic: "testing",
					needs: [],
					from: [],
				},
				{
					id: unitId("c"),
					title: "C",
					summary: "",
					topic: "Statistics",
					needs: [],
					from: [],
				},
			],
			knowledge: {},
			lessons: [],
			facts: [],
			teaching: [],
		} as unknown as Library;
		const map = upgradeMap(old, ids());
		expect(map.regions as unknown).toEqual([
			{ id: "u1", name: "Testing", island: "Testing" },
			{ id: "u2", name: "Statistics", island: "Statistics" },
		]);
		expect(map.units.map((u) => [u.title, u.region, "topic" in u])).toEqual([
			["A", regionId("u1"), false],
			["B", regionId("u1"), false],
			["C", regionId("u2"), false],
		]);
	});

	test("a library that has regions is left as it is", () => {
		const map: MapPart = {
			units: [],
			regions: [{ id: regionId("r"), name: "R", island: "I" }],
		};
		expect(upgradeMap({ ...map } as Library, ids())).toEqual(map);
	});
});

describe("keyOf", () => {
	test("names match across case, spacing, punctuation and Unicode form", () => {
		for (const [a, b] of [
			["The Mean", "  the   mean!"],
			["t-test", "T test"],
			["café", "cafe\u0301"],
			["Ｆｕｌｌ ｗｉｄｔｈ", "full width"],
			["STATISTIEK", "statistiek"],
			["Ελληνικά", "ΕΛΛΗΝΙΚΆ"],
		]) {
			expect(keyOf(defined(a))).toBe(keyOf(defined(b)));
		}
	});

	test("words that differ only in their vowel signs or accents stay apart", () => {
		for (const [a, b] of [
			["दिल", "दाल"],
			["résumé", "resume"],
			["統計", "统计"],
		]) {
			expect(keyOf(defined(a))).not.toBe(keyOf(defined(b)));
		}
	});
});

describe("finding on the map", () => {
	const regions = [
		{ id: regionId("r1"), name: "Basics", island: "Maths" },
		{ id: regionId("r2"), name: "basics", island: "Physics" },
	];

	test("a region is found by name on the island named, else the first by that name", () => {
		expect(findRegion(regions, "BASICS", "physics")?.id).toBe(regionId("r2"));
		expect(findRegion(regions, "Basics")?.id).toBe(regionId("r1"));
		expect(findRegion(regions, "Basics", "   ")?.id).toBe(regionId("r1"));
		expect(findRegion(regions, "Basics", "History")).toBeUndefined();
		expect(findRegion([], "Basics")).toBeUndefined();
	});

	test("an idea is found by title the way reads merge, and a decomposed accent still matches", () => {
		const units: Unit[] = [
			{
				id: unitId("u1"),
				title: "Théorème central",
				summary: "",
				region: regionId("r1"),
				needs: [],
				from: [],
			},
		];
		expect(findUnit(units, "the\u0301ore\u0300me CENTRAL")?.id).toBe(
			unitId("u1"),
		);
		expect(findUnit(units, "Theoreme central")).toBeUndefined();
	});

	test("a new region is trimmed and lands on the island as the map spells it", () => {
		const placed = placeIn(
			regions,
			{ region: "  Optics ", island: " PHYSICS " },
			"x",
			() => "r3",
		);
		expect(placed.region).toEqual({
			id: regionId("r3"),
			name: "Optics",
			island: "Physics",
		});
		expect(placed.regions).toHaveLength(3);
		const found = placeIn(
			regions,
			{ region: "basics" },
			"Physics",
			() => "never",
		);
		expect(found).toEqual({ regions, region: defined(regions[1]) });
	});

	test("empty regions go and a map without any stays the same object", () => {
		const map: MapPart = { units: [], regions };
		expect(withoutEmptyRegions(map).regions).toEqual([]);
		expect(withoutEmptyRegions(empty)).toBe(empty);
	});
});

describe("mergeIdeas with odd reads", () => {
	test("the same idea twice in one read is one idea", () => {
		const map = mergeIdeas(
			empty,
			[idea("Mean"), idea(" mean "), idea("MEAN!")],
			at("Page 1"),
			ids(),
		);
		expect(map.units.map((u) => [u.title, u.from])).toEqual([
			["Mean", [at("Page 1")]],
		]);
	});

	test("an idea never builds on itself, however its title is spelled", () => {
		const map = mergeIdeas(
			empty,
			[idea("A b", ["a-B", "A  B"])],
			at("Page 1"),
			ids(),
		);
		expect(map.units.map((u) => u.needs)).toEqual([[]]);
	});

	test("Hindi ideas whose names differ only in vowel signs are two ideas", () => {
		const map = mergeIdeas(
			empty,
			[idea("दिल"), idea("दाल")],
			at("Page 1"),
			ids(),
		);
		expect(map.units.map((u) => u.title)).toEqual(["दिल", "दाल"]);
	});

	test("a read with no ideas leaves the map as it was", () => {
		expect(mergeIdeas(empty, [], at("Page 1"), ids())).toEqual(empty);
	});
});
