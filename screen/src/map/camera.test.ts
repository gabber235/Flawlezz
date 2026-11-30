import { describe, expect, test } from "bun:test";
import {
	emptyLibrary,
	type Library,
	regionId,
	type Unit,
	unitId,
} from "@flawlezz/protocol";
import { cameraTarget, type Placed } from "./camera.ts";
import { overview, readableScale, scaleOf } from "./frame.ts";
import { type Box, mapModel } from "./world.ts";

const unit = (id: string, region: string): Unit => ({
	id: unitId(id),
	title: id,
	summary: "",
	region: regionId(region),
	needs: [],
	from: [],
});
const units = [
	unit("a", "Estimation"),
	unit("b", "Estimation"),
	unit("c", "Testing"),
];
const library: Library = {
	...emptyLibrary,
	units,
	regions: [
		{ id: regionId("Estimation"), name: "Estimation", island: "Statistics" },
		{ id: regionId("Testing"), name: "Testing", island: "Statistics" },
	],
};
const model = mapModel(library);
const bounds = { x: 0, y: 0, w: 2000, h: 1000 };
const placed: Placed = {
	bounds,
	at: new Map([
		[unitId("a"), { x: 100, y: 100, w: 10, h: 10 }],
		[unitId("b"), { x: 900, y: 300, w: 10, h: 10 }],
		[unitId("c"), { x: 1700, y: 800, w: 10, h: 10 }],
	]),
	regions: new Map(),
};
const phone = { w: 300, h: 400 };
const mac = { w: 1200, h: 800 };
const [a, b, c] = [unitId("a"), unitId("b"), unitId("c")];

/** The camera's view for a look, with the defaults the tutor's map uses. */
function look(
	size: { w: number; h: number },
	ideas: readonly (typeof a)[] | "all",
	more: Partial<Parameters<typeof cameraTarget>[0]> = {},
): Box {
	return cameraTarget({
		model,
		placed,
		size,
		layout: "cards",
		into: undefined,
		look: ideas,
		around: undefined,
		minimum: 520,
		...more,
	});
}

/** Whether the idea's row is wholly inside the view. */
function shows(view: Box, id: typeof a): boolean {
	const box = placed.at.get(id);
	return (
		box !== undefined &&
		view.x <= box.x &&
		view.y <= box.y &&
		view.x + view.w >= box.x + box.w &&
		view.y + view.h >= box.y + box.h
	);
}

describe("cameraTarget", () => {
	test("on a phone, every idea looked at is in view, even where names read small", () => {
		const view = look(phone, [a, b]);
		expect(shows(view, a) && shows(view, b)).toBe(true);
		expect(scaleOf(view, phone)).toBeLessThan(readableScale);
	});

	test("on a phone, the ideas named to stay in view all show, not the whole look", () => {
		const view = look(phone, [a, b, c], { around: [b, c] });
		expect(shows(view, b) && shows(view, c)).toBe(true);
		expect(shows(view, a)).toBe(false);
	});

	test("a region the learner opened is what the camera shows", () => {
		const view = look(phone, [c], { into: regionId("Estimation") });
		expect(shows(view, a) && shows(view, b)).toBe(true);
		expect(shows(view, c)).toBe(false);
	});

	test("on a Mac, one idea is framed at readable size or closer, as before", () => {
		const view = look(mac, [a]);
		expect(shows(view, a)).toBe(true);
		expect(scaleOf(view, mac)).toBeGreaterThanOrEqual(readableScale);
	});

	test("a look at all of the map as cards, where it reads whole, shows every idea", () => {
		const view = look({ w: 2400, h: 1200 }, "all");
		expect(shows(view, a) && shows(view, b) && shows(view, c)).toBe(true);
	});

	test("tiles show the whole map", () => {
		expect(look(phone, "all", { layout: "tiles" })).toEqual(
			overview(bounds, phone),
		);
	});
});
