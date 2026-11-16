import { useMemo } from "react";
import type { Library, UnitId } from "@flawlezz/protocol";
import { WorldMap } from "./WorldMap.tsx";
import { mapModel } from "./world.ts";
import { useStage } from "./use-stage.ts";
import { useJuiceRun } from "../juice/juice.ts";

/**
 * The map slid in mid lesson: the whole world for a moment, then a glide in on the ideas the
 * tutor named. Those the learner knows light up one after another, a medium sized win; one
 * still to learn is ringed.
 */
export function MapView({
	focus,
	library,
}: {
	focus: readonly UnitId[];
	library: Library;
}) {
	const model = useMemo(() => mapModel(library, focus[0]), [library, focus]);
	const known = useMemo(
		() => focus.filter((id) => library.knowledge[id]?.state === "knows"),
		[focus, library.knowledge],
	);
	const ahead = focus.find((id) => library.knowledge[id]?.state !== "knows");
	// 1: gliding in; then one idea lights per step.
	const stage = useStage([350, ...known.map((_, index) => 1300 + index * 380)]);
	const litCount = Math.max(0, stage - 1);
	const lit = useMemo(
		() => new Set(known.slice(0, litCount)),
		[known, litCount],
	);
	const before = useMemo(
		() => new Set(known.slice(litCount)),
		[known, litCount],
	);
	useJuiceRun(litCount, "medium");
	const titles = focus.flatMap(
		(id) => library.units.find((u) => u.id === id)?.title ?? [],
	);
	const story = useMemo(() => new Set(focus), [focus]);

	return (
		<div className="map-view">
			<WorldMap
				model={model}
				knowledge={library.knowledge}
				look={stage >= 1 ? focus : "all"}
				minimum={520}
				glide={1000}
				explore={true}
				around={focus}
				focus={ahead}
				lit={lit}
				before={before}
				story={story}
				label={`Your map, closed in on: ${titles.join(", ")}`}
			/>
		</div>
	);
}
