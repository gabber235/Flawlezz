import { describe, expect, test } from "bun:test";
import {
	emptyLibrary,
	regionId,
	unitId,
	type Library,
	type Unit,
} from "@flawlezz/protocol";
import {
	mapModel,
	nearest,
	viewOf,
	whatMatters,
	type MapModel,
	type RegionPlace,
} from "./world.ts";

const unit = (id: string, region: string, needs: string[] = []): Unit => ({
	id: unitId(id),
	title: id,
	summary: "",
	region: regionId(region),
	needs: needs.map(unitId),
	from: [],
});
const islandOf = new Map([
	["Estimation", "Statistics"],
	["Testing", "Statistics"],
	["Programming", "Computing"],
]);
const library = (units: Unit[]): Library => ({
	...emptyLibrary,
	units,
	regions: [...new Set(units.map((u) => u.region))].map((id) => ({
		id,
		name: id,
		island: islandOf.get(id) ?? id,
	})),
});

/** The region at the given places in the model, or a failure saying which is missing. */
function regionAt(
	model: MapModel,
	island: number,
	region: number,
): RegionPlace {
	const found = model.islands[island]?.regions[region];
	if (!found) {
		throw new Error(`the map has no region ${region} on island ${island}`);
	}
	return found;
}

const titles = (region: RegionPlace) => region.ideas.map((u) => u.title);
const arcs = (region: RegionPlace) =>
	region.arcs.map(
		(arc) => `${region.ideas[arc.from]?.title}>${region.ideas[arc.to]?.title}`,
	);

describe("mapModel", () => {
	const units = [
		unit("ci", "Estimation", ["se"]),
		unit("se", "Estimation", ["sampling"]),
		unit("sampling", "Estimation"),
		unit("spread", "Estimation", ["sampling"]),
		unit("p", "Testing", ["se"]),
		unit("power", "Testing", ["p"]),
		unit("loops", "Programming"),
	];

	test("an island per domain holds its regions, and a region its ideas; the biggest island comes first", () => {
		const model = mapModel(library(units));
		expect(
			model.islands.map((island) => [
				island.name,
				island.main,
				island.regions.map((r) => r.region.name),
			]),
		).toEqual([
			["Statistics", true, ["Estimation", "Testing"]],
			["Computing", false, ["Programming"]],
		]);
	});

	test("the focus's island comes first and is the main one", () => {
		const model = mapModel(library(units), unitId("loops"));
		expect(model.islands.map((island) => [island.name, island.main])).toEqual([
			["Computing", true],
			["Statistics", false],
		]);
	});

	test("ideas list foundations first, and regions on an island do too", () => {
		const estimation = regionAt(mapModel(library(units)), 0, 0);
		expect(titles(estimation)).toEqual(["sampling", "se", "spread", "ci"]);
	});

	test("arcs join ideas in a region, leaving out links a longer path already implies", () => {
		const region = regionAt(
			mapModel(
				library([
					unit("a", "T"),
					unit("b", "T", ["a"]),
					unit("c", "T", ["a", "b"]),
					unit("d", "T", ["c", "a"]),
				]),
			),
			0,
			0,
		);
		expect(titles(region)).toEqual(["a", "b", "c", "d"]);
		expect(arcs(region)).toEqual(["a>b", "b>c", "c>d"]);
	});

	test("what an idea builds on in other regions is kept beside it, for a tap to show", () => {
		const model = mapModel(library(units));
		const testing = regionAt(model, 0, 1);
		expect(
			[...testing.outside].map(([id, needs]) => [
				id,
				needs.map((n) => `${n.unit.title} in ${n.region.name}`),
			]),
		).toEqual([[unitId("p"), ["se in Estimation"]]]);
	});

	test("a cycle, between ideas or between regions, does not hang", () => {
		const model = mapModel(
			library([
				unit("a", "T", ["b"]),
				unit("b", "T", ["a"]),
				unit("c", "Testing", ["d"]),
				unit("d", "Estimation", ["c"]),
			]),
		);
		expect(
			model.islands.flatMap((island) => island.regions.flatMap((r) => r.ideas))
				.length,
		).toBe(4);
	});

	test("every arc runs down the list, even in a circle", () => {
		const region = regionAt(
			mapModel(
				library([
					unit("a", "T", ["c"]),
					unit("b", "T", ["a"]),
					unit("c", "T", ["b"]),
				]),
			),
			0,
			0,
		);
		expect(region.arcs.length).toBeGreaterThan(0);
		expect(region.arcs.every((arc) => arc.from < arc.to)).toBe(true);
	});

	test("ideas set aside are off the map", () => {
		const model = mapModel(
			library([unit("a", "T"), { ...unit("b", "T", ["a"]), aside: true }]),
		);
		expect(titles(regionAt(model, 0, 0))).toEqual(["a"]);
	});
});

describe("nearest", () => {
	const boxes = new Map([
		["big", { x: 0, y: 0, w: 1000, h: 1000 }],
		["small", { x: 1100, y: 0, w: 100, h: 100 }],
	]);

	test("the box under the point wins, even when another box's centre is closer", () => {
		expect(nearest(boxes, { x: 990, y: 50 })).toBe("big");
	});

	test("off every box, the closest centre wins", () => {
		expect(nearest(boxes, { x: 1300, y: 50 })).toBe("small");
		expect(nearest(new Map(), { x: 0, y: 0 })).toBeUndefined();
	});
});

describe("viewOf", () => {
	const at = new Map([
		[unitId("a"), { x: 100, y: 100, w: 10, h: 10 }],
		[unitId("b"), { x: 900, y: 300, w: 10, h: 10 }],
	]);
	const bounds = { x: 0, y: 0, w: 2000, h: 1000 };

	test("a view of some ideas holds them with room around, and is never a close up of one", () => {
		const both = viewOf(at, bounds, [unitId("a"), unitId("b")]);
		expect(both.x).toBeLessThan(100);
		expect(both.x + both.w).toBeGreaterThan(910);
		expect(viewOf(at, bounds, [unitId("a")]).w).toBe(660);
	});

	test("a view of nothing on the map shows all of it", () => {
		expect(viewOf(at, bounds, [])).toEqual(bounds);
		expect(viewOf(at, bounds, [unitId("gone")])).toEqual(bounds);
	});
});

describe("whatMatters", () => {
	const at = new Map([
		[unitId("a"), { x: 100, y: 100, w: 10, h: 10 }],
		[unitId("b"), { x: 900, y: 300, w: 10, h: 10 }],
		[unitId("c"), { x: 1500, y: 600, w: 10, h: 10 }],
	]);
	const bounds = { x: 0, y: 0, w: 2000, h: 1000 };
	const a = [unitId("a")];
	const b = [unitId("b")];
	const c = [unitId("c")];

	test("holds the ideas close, with no minimum width that would zoom a small screen out", () => {
		expect(whatMatters(at, bounds, { look: a })).toEqual({
			x: 76,
			y: 76,
			w: 58,
			h: 58,
		});
	});

	test("the opened region wins over the ideas named to stay in view, and those over the look", () => {
		const centreX = (box: { x: number; w: number } | undefined) =>
			box && box.x + box.w / 2;
		expect(
			centreX(whatMatters(at, bounds, { opened: a, around: b, look: c })),
		).toBe(105);
		expect(centreX(whatMatters(at, bounds, { around: b, look: c }))).toBe(905);
		expect(centreX(whatMatters(at, bounds, { look: c }))).toBe(1505);
	});

	test("a look over all of the map names nothing that matters", () => {
		expect(whatMatters(at, bounds, { look: "all" })).toBeUndefined();
	});
});
