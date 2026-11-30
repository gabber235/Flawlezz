import type { RegionId, UnitId } from "@flawlezz/protocol";
import { frame, type Layout, overview, type Size } from "./frame.ts";
import { type Box, type MapModel, viewOf } from "./world.ts";

/** Room kept around the ideas that matter when the camera must zoom out to show them all. */
const closeRoom = 24;

/** Where the browser put the map, each idea, and each region, in map units. */
export interface Placed {
	/** The whole map, in map units. */
	readonly bounds: Box;
	/** Each idea's row, its dot and full name, in map units; only while cards show them. */
	readonly at: ReadonlyMap<UnitId, Box>;
	/** Each region's card or tile, in map units. */
	readonly regions: ReadonlyMap<RegionId, Box>;
}

/**
 * Where the camera looks: all of the map as tiles; otherwise the region the learner opened,
 * or the look, centred on `around` and showing all of it.
 */
export function cameraTarget({
	model,
	placed,
	size,
	layout,
	into,
	look,
	around,
	minimum,
}: {
	model: MapModel;
	placed: Placed;
	size: Size;
	layout: Layout;
	into: RegionId | undefined;
	look: readonly UnitId[] | "all";
	around: readonly UnitId[] | undefined;
	minimum: number | undefined;
}): Box {
	if (layout === "tiles") {
		return overview(placed.bounds, size);
	}
	const openedIdeas =
		into &&
		model.islands
			.flatMap((island) => island.regions)
			.find((place) => place.region.id === into)
			?.ideas.map((unit) => unit.id);
	const opened =
		openedIdeas && viewOf(placed.at, placed.bounds, openedIdeas, minimum);
	const camera =
		opened ??
		(look === "all"
			? placed.bounds
			: viewOf(placed.at, placed.bounds, look, minimum));
	// What must show whole: the opened region, else the ideas named to stay in view, else the
	// look. Close around them: a wide room or a minimum width would zoom a small screen out
	// further than the ideas need.
	const matters = openedIdeas ?? around ?? (look === "all" ? undefined : look);
	return frame(
		camera,
		size,
		placed.bounds,
		matters && viewOf(placed.at, placed.bounds, matters, 0, closeRoom),
	);
}
