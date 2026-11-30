import type { RegionId, UnitId } from "@flawlezz/protocol";
import { frame, type Layout, overview, type Size } from "./frame.ts";
import { type Box, type MapModel, viewOf } from "./world.ts";

/** Room kept around the ideas that matter when the camera must zoom out to show them all. */
const closeRoom = 24;

/**
 * What the camera must show all of: the ideas of the region the learner opened, else those
 * named to stay in view, else those looked at (a look over all of the map names none). Close
 * around them: a wide room or a minimum width would zoom a small screen out further than the
 * ideas need.
 */
function whatMatters(
	at: ReadonlyMap<UnitId, Box>,
	bounds: Box,
	opened: readonly UnitId[] | undefined,
	named: readonly UnitId[] | undefined,
	look: readonly UnitId[] | "all",
): Box | undefined {
	const ids = opened ?? named ?? (look === "all" ? undefined : look);
	return ids && viewOf(at, bounds, ids, 0, closeRoom);
}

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
	const matters = whatMatters(
		placed.at,
		placed.bounds,
		openedIdeas,
		around,
		look,
	);
	return frame(camera, size, placed.bounds, matters);
}
