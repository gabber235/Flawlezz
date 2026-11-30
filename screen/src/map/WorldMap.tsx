import {
	useEffect,
	useEffectEvent,
	useLayoutEffect,
	useRef,
	useState,
} from "react";
import { flushSync } from "react-dom";
import {
	regionId,
	unitId,
	type Library,
	type RegionId,
	type UnitId,
} from "@flawlezz/protocol";
import {
	nearest,
	viewOf,
	type Box,
	type IslandPlace,
	type MapModel,
	type RegionPlace,
} from "./world.ts";
import {
	frame,
	islandsOnly,
	layoutAfter,
	onDevicePixel,
	overview,
	panBy,
	readableScale,
	scaleOf,
	zoomAt,
	type Layout,
	type Size,
} from "./frame.ts";
import "./map.css";

interface WorldMapProps {
	readonly model: MapModel;
	readonly knowledge: Library["knowledge"];
	/** What the camera looks at: these ideas with some room around them, or all of the map. It glides there over `glide` milliseconds. */
	readonly look: readonly UnitId[] | "all";
	/** How wide a look at ideas is at least, in map units, so one idea is not a close-up. */
	readonly minimum?: number;
	readonly glide?: number;
	/**
	 * A map to look around in: it frames the camera no smaller than its names read, showing a
	 * part centred on `around` instead (smaller only where `around` would not fit, as on a
	 * phone), and the learner drags, scrolls, pinches, or
	 * uses the arrow and plus and minus keys to move and zoom, and taps an idea to see what it
	 * builds on.
	 */
	readonly explore?: boolean;
	/** What stays in view, all of it, when the look cannot show all of itself readably; the look by default. */
	readonly around?: readonly UnitId[];
	/** Today's idea: ringed, and its region outlined as where the learner is. */
	readonly focus?: UnitId | undefined;
	/** Ideas that just became the learner's: they light up, with a pop. */
	readonly lit?: ReadonlySet<UnitId>;
	/** Ideas drawn as not known yet, whatever the knowledge says, until they light up. */
	readonly before?: ReadonlySet<UnitId>;
	/** The ideas this moment is about: the arcs between them stand out. */
	readonly story?: ReadonlySet<UnitId> | undefined;
	readonly label: string;
}

/** Height of one idea's row in a region's list, in map units; arcs are drawn on it. */
const row = 32;

/** Room the camera keeps around the ideas that matter when it must zoom out to show them all. */
const aroundRoom = 24;

/**
 * How the view meets the drawing area: the way an SVG viewBox does, all of it showing,
 * centred; and whether it is so far out that only the islands show.
 */
function fitView(
	view: Box | undefined,
	size: (Size & { readonly left: number; readonly top: number }) | undefined,
	layout: Layout,
) {
	if (!(size && view)) {
		return {
			scale: readableScale,
			shift: { x: 0, y: 0 },
			far: islandsOnly(layout, readableScale),
		};
	}
	const scale = Math.min(size.w / view.w, size.h / view.h);
	const ratio = globalThis.devicePixelRatio || 1;
	return {
		scale,
		shift: {
			x: onDevicePixel(
				size.left + (size.w - view.w * scale) / 2 - view.x * scale,
				ratio,
			),
			y: onDevicePixel(
				size.top + (size.h - view.h * scale) / 2 - view.y * scale,
				ratio,
			),
		},
		far: islandsOnly(layout, scaleOf(view, size)),
	};
}

/** Names joined as a sentence: "a", "a and b", "a, b and c". */
function inWords(names: readonly string[]): string {
	if (names.length < 2) {
		return names.join("");
	}
	return `${names.slice(0, -1).join(", ")} and ${names.at(-1) ?? ""}`;
}

/** Zoom in, zoom out, and the whole map; a factor of 0 asks for the whole map. */
function ZoomButtons({ zoom }: { zoom: (factor: number) => void }) {
	return (
		<fieldset className="map-zoom" aria-label="Zoom the map">
			<button type="button" onClick={() => zoom(1.4)} aria-label="Zoom in">
				<svg viewBox="0 0 12 12" aria-hidden={true}>
					<path d="M6 2v8M2 6h8" />
				</svg>
			</button>
			<button type="button" onClick={() => zoom(1 / 1.4)} aria-label="Zoom out">
				<svg viewBox="0 0 12 12" aria-hidden={true}>
					<path d="M2 6h8" />
				</svg>
			</button>
			<button
				type="button"
				onClick={() => zoom(0)}
				aria-label="Show the whole map"
			>
				<svg viewBox="0 0 12 12" aria-hidden={true}>
					<path d="M1.5 4.5v-3h3M7.5 1.5h3v3M10.5 7.5v3h-3M4.5 10.5h-3v-3" />
				</svg>
			</button>
		</fieldset>
	);
}

/**
 * Runs `apply`, which turns the map to another layout, as a view transition, so each card
 * morphs into its tile or back; at once without the map, view transitions, or motion.
 */
function morphLayout(map: HTMLDivElement | null, apply: () => void) {
	if (
		!(map && document.startViewTransition) ||
		globalThis.matchMedia?.("(prefers-reduced-motion: reduce)").matches
	) {
		return apply();
	}
	// The morph draws above the whole page; clipped to the map, so it never covers the rest.
	const page = document.documentElement;
	const rect = map.getBoundingClientRect();
	page.style.setProperty(
		"--map-morph-clip",
		`inset(${rect.top}px ${window.innerWidth - rect.right}px ${window.innerHeight - rect.bottom}px ${rect.left}px)`,
	);
	page.dataset.mapMorphing = "";
	map.dataset.morphing = "";
	document
		.startViewTransition(() => flushSync(apply))
		.finished.finally(() => {
			delete map.dataset.morphing;
			delete page.dataset.mapMorphing;
			page.style.removeProperty("--map-morph-clip");
		});
}

/**
 * Where the camera looks: all of the map as tiles; otherwise the region the learner opened,
 * or the look, centred on `around` and showing all of it.
 */
function cameraTarget({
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
	// What matters, close around it: the camera zooms out until all of it shows, so a wide
	// room or a minimum width would zoom a small screen out further than the ideas need.
	const matters = openedIdeas ?? around ?? (look === "all" ? undefined : look);
	const aroundBox =
		matters && viewOf(placed.at, placed.bounds, matters, 0, aroundRoom);
	return frame(camera, size, placed.bounds, aroundBox);
}

type DotState = "knows" | "partly" | "not-yet" | "unknown" | "lit";

function stateOf(
	id: UnitId,
	knowledge: Library["knowledge"],
	lit?: ReadonlySet<UnitId>,
	before?: ReadonlySet<UnitId>,
): DotState {
	if (lit?.has(id)) {
		return "lit";
	}
	if (before?.has(id)) {
		return "not-yet";
	}
	return knowledge[id]?.state ?? "unknown";
}

const stateWords: Record<DotState, string> = {
	knows: "you know it",
	partly: "you partly know it",
	"not-yet": "not yet",
	unknown: "not explored yet",
	lit: "just learned",
};

const isKnown = (state: DotState) => state === "knows" || state === "lit";

interface Marks {
	readonly stateFor: (id: UnitId) => DotState;
	readonly focus?: UnitId | undefined;
	readonly story?: ReadonlySet<UnitId> | undefined;
	readonly picked?: UnitId | undefined;
}

/**
 * One island: its name, its regions, and from afar its name and how much of it is known.
 * `morph` names it, by its place on the map, for morphing between layouts; its regions take
 * names from it.
 */
function Island({
	island,
	morph,
	...marks
}: { island: IslandPlace; morph: string } & Marks) {
	const ideas = island.regions.flatMap((region) => region.ideas);
	const known = ideas.filter((unit) => isKnown(marks.stateFor(unit.id))).length;
	return (
		<section
			className="map-island"
			data-main={island.main || undefined}
			style={{ "--morph": morph } as React.CSSProperties}
		>
			<h3 className="map-island-name">{island.name}</h3>
			<div className="map-regions">
				{island.regions.map((region, index) => (
					<RegionCard
						key={region.region.id}
						place={region}
						morph={`${morph}-${index}`}
						{...marks}
					/>
				))}
			</div>
			<div className="map-island-far">
				<span className="map-island-far-name">{island.name}</span>
				<Progress known={known} total={ideas.length} />
			</div>
		</section>
	);
}

function Progress({ known, total }: { known: number; total: number }) {
	return (
		<span className="map-progress" title={`${known} of ${total} known`}>
			<i style={{ width: `${total === 0 ? 0 : (known / total) * 100}%` }} />
		</span>
	);
}

/** How far an arc bows out to the left: further for ideas further apart, so arcs nest instead of overlapping. */
const bow = (rows: number) => Math.min(96, 6 + rows * 12);

/** A region: as a card, its name, how much of it is known, and its ideas as a list with arcs; as a tile, its name and a row of dots. */
function RegionCard({
	place,
	morph,
	stateFor,
	focus,
	story,
	picked,
}: { place: RegionPlace; morph: string } & Marks) {
	const rows = place.ideas.map((unit) => ({ unit, state: stateFor(unit.id) }));
	const known = rows.filter(({ state }) => isKnown(state)).length;
	const gutter = Math.max(
		0,
		...place.arcs.map((arc) => bow(arc.to - arc.from) - 3),
	);
	const here = place.ideas.some((unit) => unit.id === focus);
	const isLit = ({ from, to }: { from: number; to: number }) => {
		const [a, b] = [place.ideas[from]?.id, place.ideas[to]?.id];
		if (a === undefined || b === undefined) {
			return false;
		}
		return (story?.has(a) && story.has(b)) || a === picked || b === picked;
	};
	return (
		<article
			className="map-region"
			data-region={place.region.id}
			data-here={here || undefined}
			style={
				{ "--morph": morph, "--gutter": `${gutter}px` } as React.CSSProperties
			}
		>
			<header className="map-region-head">
				<h4>{place.region.name}</h4>
				<Progress known={known} total={place.ideas.length} />
			</header>
			<div className="map-ideas">
				<svg
					className="map-arcs"
					width={gutter + 8}
					height={place.ideas.length * row}
					aria-hidden={true}
				>
					{[...place.arcs]
						.sort((a, b) => Number(isLit(a)) - Number(isLit(b)))
						.map((arc) => {
							const top = arc.from * row + row / 2;
							const bottom = arc.to * row + row / 2;
							// From the middle of one dot to the middle of the other; the dots cover the ends.
							const x = gutter + 7;
							return (
								<path
									key={`${arc.from}-${arc.to}`}
									className="map-arc"
									data-lit={isLit(arc) || undefined}
									d={`M ${x} ${top} A ${bow(arc.to - arc.from)} ${(bottom - top) / 2} 0 0 0 ${x} ${bottom}`}
								/>
							);
						})}
				</svg>
				<ol>
					{rows.map(({ unit, state }) => {
						const outside =
							unit.id === picked ? place.outside.get(unit.id) : undefined;
						return (
							<li
								key={unit.id}
								className="map-idea"
								data-unit={unit.id}
								data-state={state}
								data-focus={unit.id === focus || undefined}
								data-picked={unit.id === picked || undefined}
								title={`${unit.title}: ${stateWords[state]}`}
							>
								<span className="map-dot" />
								<span className="map-idea-name">{unit.title}</span>
								{outside !== undefined && (
									<span className="map-idea-outside">
										Also builds on{" "}
										{inWords(
											outside.map(
												(need) => `${need.unit.title} (${need.region.name})`,
											),
										)}
									</span>
								)}
							</li>
						);
					})}
				</ol>
			</div>
			<div className="map-tile">
				<span className="map-tile-name">{place.region.name}</span>
				<span className="map-strip">
					{rows.map(({ unit, state }) => (
						<i
							key={unit.id}
							data-state={state}
							data-focus={unit.id === focus || undefined}
						/>
					))}
				</span>
			</div>
		</article>
	);
}

interface Placed {
	/** The whole map, in map units. */
	readonly bounds: Box;
	/** Each idea's row, its dot and full name, in map units; only while cards show them. */
	readonly at: ReadonlyMap<UnitId, Box>;
	/** Each region's card or tile, in map units. */
	readonly regions: ReadonlyMap<RegionId, Box>;
}

/**
 * Where the browser put the map, each idea, and each region, in map units (unzoomed CSS
 * pixels), measured before paint, again for a new layout, and whenever the map's size
 * changes, such as when a font loads.
 */
function usePlaced(
	root: React.RefObject<HTMLDivElement | null>,
	model: MapModel,
	layout: Layout,
): Placed | undefined {
	const [placed, setPlaced] = useState<Placed>();
	useLayoutEffect(() => {
		const element = root.current;
		if (!element) {
			return;
		}
		const measure = () => {
			const origin = element.getBoundingClientRect();
			// The map is drawn zoomed; its own width undoes the zoom.
			const scale = origin.width / element.offsetWidth || 1;
			const boxes = <K extends string>(
				ids: readonly K[],
				selector: (id: string) => string,
			) =>
				new Map(
					ids.flatMap((id) => {
						const found = element.querySelector(selector(CSS.escape(id)));
						const rect = found?.getBoundingClientRect();
						// Hidden in this layout.
						if (!rect || rect.width === 0) {
							return [];
						}
						return [
							[
								id,
								{
									x: (rect.left - origin.left) / scale,
									y: (rect.top - origin.top) / scale,
									w: rect.width / scale,
									h: rect.height / scale,
								},
							] as const,
						];
					}),
				);
			const regions = model.islands.flatMap((island) => island.regions);
			// Tiles hide the ideas' rows.
			const ideas =
				layout === "cards"
					? regions.flatMap((place) => place.ideas.map((unit) => unit.id))
					: [];
			setPlaced({
				bounds: { x: 0, y: 0, w: element.offsetWidth, h: element.offsetHeight },
				at: boxes(ideas, (id) => `.map-idea[data-unit="${id}"]`),
				regions: boxes(
					regions.map((place) => place.region.id),
					(id) => `.map-region[data-region="${id}"]`,
				),
			});
		};
		measure();
		const observer = new ResizeObserver(measure);
		observer.observe(element);
		return () => observer.disconnect();
	}, [root, model, layout]);
	return placed;
}

/**
 * The view, gliding to `target` with an ease in and out when the camera (`cameraKey`) moves;
 * instant under reduced motion, when only the drawing area changed size, and in a new
 * `layout`, whose map units are another map's.
 */
function useCamera(
	target: Box | undefined,
	glide: number,
	cameraKey: string,
	layout: Layout,
): Box | undefined {
	const [view, setView] = useState(target);
	const current = useRef(target);
	const lastCamera = useRef(cameraKey);
	const lastLayout = useRef(layout);
	// The target by value, so a new but equal box does not restart the glide.
	const [steady, setSteady] = useState(target);
	if (!sameBox(steady, target)) {
		setSteady(target);
	}
	/** Whether the camera moved since the last target, in the same layout: only then does the view glide. */
	const cameraMoved = useEffectEvent(() => {
		const moved = lastCamera.current !== cameraKey;
		const relaid = lastLayout.current !== layout;
		lastCamera.current = cameraKey;
		lastLayout.current = layout;
		return moved && !relaid;
	});
	// Before paint, so the map never shows a frame at the old view after it was placed.
	useLayoutEffect(() => {
		const goal = steady;
		if (!goal) {
			return;
		}
		const from = current.current;
		const reduced = globalThis.matchMedia?.(
			"(prefers-reduced-motion: reduce)",
		).matches;
		const moved = cameraMoved();
		if (!from || glide <= 0 || reduced || !moved) {
			current.current = goal;
			setView(goal);
			return;
		}
		const start = performance.now();
		let request = requestAnimationFrame(function step(now) {
			const t = Math.min(1, (now - start) / glide);
			const e = t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
			const next = {
				x: mix(from.x, goal.x, e),
				y: mix(from.y, goal.y, e),
				w: mix(from.w, goal.w, e),
				h: mix(from.h, goal.h, e),
			};
			current.current = next;
			setView(next);
			if (t < 1) {
				request = requestAnimationFrame(step);
			}
		});
		return () => cancelAnimationFrame(request);
	}, [steady, glide]);
	return view;
}

const sameBox = (a: Box | undefined, b: Box | undefined) =>
	a === b ||
	(a !== undefined &&
		b !== undefined &&
		a.x === b.x &&
		a.y === b.y &&
		a.w === b.w &&
		a.h === b.h);

/** The drawing area inside the map's padding, and where it starts, followed as it resizes. */
function useDrawingSize(
	container: React.RefObject<HTMLDivElement | null>,
): (Size & { readonly left: number; readonly top: number }) | undefined {
	const [size, setSize] = useState<Size & { left: number; top: number }>();
	// Measured before the first paint, so the first frame is already readable.
	useLayoutEffect(() => {
		const element = container.current;
		if (!element) {
			return;
		}
		const read = () => {
			const style = getComputedStyle(element);
			const left = Number.parseFloat(style.paddingLeft);
			const top = Number.parseFloat(style.paddingTop);
			const w =
				element.clientWidth - left - Number.parseFloat(style.paddingRight);
			const h =
				element.clientHeight - top - Number.parseFloat(style.paddingBottom);
			if (w > 0 && h > 0) {
				setSize((old) =>
					old?.w === w && old.h === h && old.left === left && old.top === top
						? old
						: { w, h, left, top },
				);
			}
		};
		read();
		const observer = new ResizeObserver(read);
		observer.observe(element);
		return () => observer.disconnect();
	}, [container]);
	return size;
}

interface Look {
	readonly view: Box;
	readonly size: Size;
	readonly world: Box;
	readonly setView: (view: Box) => void;
	/** Zooms from a view by a factor around a map point; true when that turned the layout, which ends a pinch. */
	readonly zoom: (
		from: Box,
		factor: number,
		point: { x: number; y: number },
	) => boolean;
	/** A tap that did not drag. */
	readonly pick: (picked: Picked) => void;
}

/** What a tap landed on: an idea, a region, both, or open map. */
interface Picked {
	readonly unit?: UnitId | undefined;
	readonly region?: RegionId | undefined;
}

/** How far a pointer may move and still count as a tap, in CSS pixels. */
const tapSlop = 5;

/** Drag, scroll, pinch, and keys move and zoom the view. Absent `look`, the map only shows. */
function useLook(
	container: React.RefObject<HTMLDivElement | null>,
	look: Look | undefined,
) {
	const latest = useRef(look);
	latest.current = look;
	const on = look !== undefined;
	useEffect(() => {
		const element = container.current;
		if (!(on && element)) {
			return;
		}
		// The map point under a place on screen.
		const pointAt = (
			clientX: number,
			clientY: number,
			{ view, size }: Look,
		) => {
			const rect = element.getBoundingClientRect();
			const style = getComputedStyle(element);
			const scale = scaleOf(view, size);
			return {
				x:
					view.x +
					(clientX - rect.left - Number.parseFloat(style.paddingLeft)) / scale,
				y:
					view.y +
					(clientY - rect.top - Number.parseFloat(style.paddingTop)) / scale,
			};
		};
		let dragFrom:
			| {
					x: number;
					y: number;
					view: Box;
					id: number;
					picked: Picked;
					moved: boolean;
			  }
			| undefined;
		const down = (event: globalThis.PointerEvent) => {
			const now = latest.current;
			if (!now || event.button !== 0) {
				return;
			}
			// Read before capture, which sends every later event to the map itself.
			const target = event.target as Element | null;
			const unit = target?.closest?.("[data-unit]")?.getAttribute("data-unit");
			const region = target
				?.closest?.("[data-region]")
				?.getAttribute("data-region");
			const picked = {
				unit: unit ? unitId(unit) : undefined,
				region: region ? regionId(region) : undefined,
			};
			dragFrom = {
				x: event.clientX,
				y: event.clientY,
				view: now.view,
				id: event.pointerId,
				picked,
				moved: false,
			};
			element.setPointerCapture(event.pointerId);
			element.dataset.dragging = "";
		};
		const move = (event: globalThis.PointerEvent) => {
			const now = latest.current;
			if (!(now && dragFrom) || event.pointerId !== dragFrom.id) {
				return;
			}
			if (
				!dragFrom.moved &&
				Math.hypot(event.clientX - dragFrom.x, event.clientY - dragFrom.y) <
					tapSlop
			) {
				return;
			}
			dragFrom.moved = true;
			const scale = scaleOf(dragFrom.view, now.size);
			now.setView(
				panBy(
					dragFrom.view,
					(dragFrom.x - event.clientX) / scale,
					(dragFrom.y - event.clientY) / scale,
					now.size,
					now.world,
				),
			);
		};
		const up = (event: globalThis.PointerEvent) => {
			if (dragFrom?.id !== event.pointerId) {
				return;
			}
			if (!dragFrom.moved && event.type === "pointerup") {
				latest.current?.pick(dragFrom.picked);
			}
			dragFrom = undefined;
			delete element.dataset.dragging;
		};
		// A trackpad pinch arrives as a wheel with Ctrl held; a scroll moves the map.
		const wheel = (event: WheelEvent) => {
			const now = latest.current;
			if (!now) {
				return;
			}
			event.preventDefault();
			if (event.ctrlKey) {
				now.zoom(
					now.view,
					Math.exp(-event.deltaY * 0.01),
					pointAt(event.clientX, event.clientY, now),
				);
			} else {
				const scale = scaleOf(now.view, now.size);
				now.setView(
					panBy(
						now.view,
						event.deltaX / scale,
						event.deltaY / scale,
						now.size,
						now.world,
					),
				);
			}
		};
		// Safari reports a pinch as gesture events too.
		let pinchFrom: { view: Box; point: { x: number; y: number } } | undefined;
		const gestureStart = (event: Event) => {
			const now = latest.current;
			if (!now) {
				return;
			}
			event.preventDefault();
			const { clientX, clientY } = event as unknown as {
				clientX: number;
				clientY: number;
			};
			pinchFrom = { view: now.view, point: pointAt(clientX, clientY, now) };
		};
		const gestureChange = (event: Event) => {
			const now = latest.current;
			if (!(now && pinchFrom)) {
				return;
			}
			event.preventDefault();
			if (
				now.zoom(
					pinchFrom.view,
					(event as unknown as { scale: number }).scale,
					pinchFrom.point,
				)
			) {
				pinchFrom = undefined;
			}
		};
		const keys = (event: globalThis.KeyboardEvent) => {
			const now = latest.current;
			if (!now || event.metaKey || event.ctrlKey || event.altKey) {
				return;
			}
			const step = 80 / scaleOf(now.view, now.size);
			const pan = new Map<string, readonly [number, number]>([
				["ArrowLeft", [-step, 0]],
				["ArrowRight", [step, 0]],
				["ArrowUp", [0, -step]],
				["ArrowDown", [0, step]],
			]).get(event.key);
			const middle = {
				x: now.view.x + now.view.w / 2,
				y: now.view.y + now.view.h / 2,
			};
			if (pan) {
				now.setView(panBy(now.view, pan[0], pan[1], now.size, now.world));
			} else if (event.key === "+" || event.key === "=") {
				now.zoom(now.view, 1.25, middle);
			} else if (event.key === "-") {
				now.zoom(now.view, 0.8, middle);
			} else {
				return;
			}
			event.preventDefault();
		};
		element.addEventListener("pointerdown", down);
		element.addEventListener("pointermove", move);
		element.addEventListener("pointerup", up);
		element.addEventListener("pointercancel", up);
		element.addEventListener("wheel", wheel, { passive: false });
		element.addEventListener("gesturestart", gestureStart);
		element.addEventListener("gesturechange", gestureChange);
		element.addEventListener("keydown", keys);
		return () => {
			element.removeEventListener("pointerdown", down);
			element.removeEventListener("pointermove", move);
			element.removeEventListener("pointerup", up);
			element.removeEventListener("pointercancel", up);
			element.removeEventListener("wheel", wheel);
			element.removeEventListener("gesturestart", gestureStart);
			element.removeEventListener("gesturechange", gestureChange);
			element.removeEventListener("keydown", keys);
		};
	}, [container, on]);
}

const mix = (a: number, b: number, t: number) => a + (b - a) * t;

/**
 * The learner's world: islands of whole domains, each with a card per region listing its
 * ideas foundations first, with arcs on the left for what builds on what. The browser lays
 * the cards out, so names are real text: full, left aligned, never cut. Zoomed out past where
 * idea names read, each card turns into an even tile of its name and a row of its dots, and
 * from afar each island shows only its name, so a big map stays calm. Meaning never lives
 * only in colour: every dot has its state in its accessible name.
 */
export function WorldMap({
	model,
	knowledge,
	look,
	minimum,
	glide = 0,
	explore,
	around,
	focus,
	lit,
	before,
	story,
	label,
}: WorldMapProps) {
	const element = useRef<HTMLDivElement>(null);
	const root = useRef<HTMLDivElement>(null);
	const size = useDrawingSize(element);
	const lookKey = look === "all" ? "all" : look.join(" ");
	// A look at all of the map shows tiles; a look at ideas shows their cards.
	const [layout, setLayout] = useState<Layout>(
		look === "all" ? "tiles" : "cards",
	);
	// The region the learner opened from the tiles, which the camera then looks at.
	const [into, setInto] = useState<RegionId>();
	// Where the learner moved to; a new look takes the view back.
	const [own, setOwn] = useState<Box | undefined>();
	const [picked, setPicked] = useState<UnitId>();
	const placed = usePlaced(root, model, layout);

	/** Turns the map to `next`, each card morphing into its tile or back, so the eye can follow. */
	const switchTo = (next: Layout, region?: RegionId) => {
		const apply = () => {
			setLayout(next);
			setInto(region);
			setOwn(undefined);
			setPicked(undefined);
		};
		morphLayout(element.current, apply);
	};
	// Only a new look moves the camera; the layout it is in now is read, not followed.
	const turnToLook = useEffectEvent(() => {
		const next = look === "all" ? "tiles" : "cards";
		if (next === layout) {
			setOwn(undefined);
			setInto(undefined);
		} else {
			switchTo(next);
		}
	});
	const lookedAt = useRef(lookKey);
	useLayoutEffect(() => {
		if (lookedAt.current === lookKey) {
			return;
		}
		lookedAt.current = lookKey;
		turnToLook();
	}, [lookKey]);

	const target =
		placed &&
		size &&
		cameraTarget({ model, placed, size, layout, into, look, around, minimum });
	const glided = useCamera(target, glide, `${lookKey} ${into ?? ""}`, layout);
	const view = own ?? glided;

	/** Zooms by `factor` around a map point, turning to the other layout past this one's limit; true when it turned. */
	const zoomBy = (
		from: Box,
		factor: number,
		point: { x: number; y: number },
	) => {
		if (!(size && placed) || element.current?.dataset.morphing !== undefined) {
			return true;
		}
		const next = layoutAfter(
			layout,
			scaleOf(from, size),
			factor,
			size,
			placed.bounds,
		);
		if (next !== layout) {
			switchTo(
				next,
				next === "cards" ? nearest(placed.regions, point) : undefined,
			);
			return true;
		}
		setOwn(zoomAt(from, factor, point, size, placed.bounds, layout));
		return false;
	};
	const pick = ({ unit, region }: Picked) => {
		if (layout === "tiles") {
			if (region) {
				switchTo("cards", region);
			}
		} else {
			setPicked((old) => (unit === old ? undefined : unit));
		}
	};
	useLook(
		element,
		explore && size && view && placed
			? {
					view,
					size,
					world: placed.bounds,
					setView: setOwn,
					zoom: zoomBy,
					pick,
				}
			: undefined,
	);
	const zoom = (factor: number) => {
		if (!view) {
			return;
		}
		if (factor > 0) {
			zoomBy(view, factor, { x: view.x + view.w / 2, y: view.y + view.h / 2 });
		} else if (layout === "cards") {
			switchTo("tiles");
		} else {
			setOwn(undefined);
		}
	};

	const { scale, shift, far } = fitView(view, size, layout);
	const stateFor = (id: UnitId) => stateOf(id, knowledge, lit, before);

	return (
		<>
			<div
				ref={element}
				className="world-map"
				data-explore={explore || undefined}
				data-layout={layout}
				data-islands={far || undefined}
				role="img"
				aria-label={
					explore
						? `${label}. Drag, or use the arrow keys, to look around; plus and minus zoom. Tap an idea to see what it builds on.`
						: label
				}
				tabIndex={explore ? 0 : undefined}
			>
				<div
					ref={root}
					className="map-world"
					aria-hidden={true}
					style={
						{
							transform: `translate(${shift.x}px, ${shift.y}px) scale(${scale})`,
							visibility: view ? undefined : "hidden",
							"--inverse": 1 / scale,
						} as React.CSSProperties
					}
				>
					{model.islands.map((island, index) => (
						<Island
							key={island.name}
							island={island}
							morph={`island-${index}`}
							stateFor={stateFor}
							focus={focus}
							story={story}
							picked={picked}
						/>
					))}
				</div>
			</div>
			{explore ? <ZoomButtons zoom={zoom} /> : null}
		</>
	);
}
