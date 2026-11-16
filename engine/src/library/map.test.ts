import { describe, expect, test } from "bun:test";
import {
	materialId,
	regionId,
	unitId,
	type Library,
	type Unit,
	type UnitSource,
} from "@flawlezz/protocol";
import { mergeIdeas, upgradeMap, type MapPart } from "./map.ts";
import { defined } from "../test-support.ts";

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
