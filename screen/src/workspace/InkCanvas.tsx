import {
	useEffect,
	useEffectEvent,
	useLayoutEffect,
	useRef,
	useState,
} from "react";
import {
	clamp,
	panBy,
	startCamera,
	toPage,
	unit,
	zoomAround,
	type Camera,
	type View,
} from "./ink-camera.ts";
import {
	bounds,
	compact,
	erase,
	eraserReach,
	lassoed,
	moved,
	paintOrder,
	pageWidth,
	pairs,
	penSize,
	ruleGap,
	scribbledOut,
	segments,
	speedPressure,
	straightened,
	strokePath,
	thinned,
	type Box,
	type Pen,
	type Stroke,
} from "./ink.ts";

interface InkCanvasProps {
	readonly strokes: readonly Stroke[];
	/** Strokes drawn, erased or moved; called once the pointer lifts. */
	readonly onChange: (strokes: readonly Stroke[]) => void;
	readonly tool: InkTool;
	/** The pen's colour; the marker has its own. */
	readonly color: "ink" | "accent";
	readonly readOnly: boolean;
	/** False when the page is full: the eraser and the lasso still work, the pens do not. */
	readonly canAdd: boolean;
	readonly label: string;
	/** A two finger tap. */
	readonly onUndo: () => void;
	/** A three finger tap. */
	readonly onRedo: () => void;
}

/** Room left below the lowest ink, in page units, so there is always space to keep writing. */
const roomBelow = 320;

/** How long the pen rests at the end of a line before it snaps straight, in milliseconds. */
const holdTime = 450;

/** How long crossed out or erased ink takes to fade, in milliseconds. */
const fadeTime = 220;

/** How long the eraser's trail lingers, in milliseconds. */
const trailTime = 160;

/** After a pen lifts, fingers are ignored this long: the palm usually lands or lifts just then. */
const palmTime = 400;

type Action =
	| {
			kind: "draw";
			id: number;
			pen: Pen;
			points: number[];
			ahead: number[];
			at: number;
			straight: boolean;
			anchor: [number, number];
	  }
	| {
			kind: "erase";
			id: number;
			left: readonly Stroke[];
			trail: { x: number; y: number; at: number }[];
	  }
	| { kind: "lasso"; id: number; loop: number[] }
	| { kind: "move"; id: number; from: [number, number]; by: [number, number] };
type DrawAction = Extract<Action, { kind: "draw" }>;

type EraseAction = Extract<Action, { kind: "erase" }>;

interface Fingers {
	readonly at: Map<number, { x: number; y: number }>;
	started: number;
	most: number;
	travel: number;
	/** Whether these fingers pan and zoom; a single finger that has never seen a pen draws instead. */
	gesture: boolean;
}

interface Colors {
	ink: string;
	accent: string;
	marker: string;
	rule: string;
	soft: string;
	/** How strong the marker is: lighter on dark paper, where light ink lies on it. */
	marking: number;
}

/** What the canvases show, besides what the pointer is doing now. */
interface Scene {
	readonly strokes: readonly Stroke[];
	readonly camera: Camera;
	readonly view: View;
	readonly selection: readonly number[];
	readonly pageHeight: number;
	readonly colors: Colors;
	readonly readOnly: boolean;
	readonly tool: InkTool;
	readonly color: "ink" | "accent";
}

const startColors: Colors = {
	ink: "#1f1d33",
	accent: "#5b5bf0",
	marker: "#ffc53d",
	rule: "#ece3d6",
	soft: "#6d6a85",
	marking: 0.45,
};

const paths = new WeakMap<Stroke, Path2D>();

function pathOf(stroke: Stroke): Path2D {
	let path = paths.get(stroke);
	if (!path) {
		path = new Path2D(strokePath(stroke.points, stroke.pen));
		paths.set(stroke, path);
	}
	return path;
}

/** The last x, y and pressure of a stroke's points, or undefined while it has none. */
function lastPoint(points: readonly number[]) {
	const [x, y, pressure] = points.slice(-3);
	if (x === undefined || y === undefined || pressure === undefined) {
		return;
	}
	return { x, y, pressure };
}

const fillFor = (colors: Colors, pen: Pen) => colors[pen];

/** Clears the canvas and sets it to page units; `u` is page units to CSS pixels. */
function prepare(canvas: HTMLCanvasElement, { camera: c, view: v }: Scene) {
	const context = canvas.getContext("2d");
	if (!context) {
		throw new Error("the pad could not get a canvas to draw on");
	}
	const ratio = window.devicePixelRatio || 1;
	const u = unit(c, v) * ratio;
	context.setTransform(1, 0, 0, 1, 0, 0);
	context.clearRect(0, 0, canvas.width, canvas.height);
	context.setTransform(u, 0, 0, u, -c.x * u, -c.y * u);
	return { context, u: u / ratio };
}

function paintStroke(
	context: CanvasRenderingContext2D,
	colors: Colors,
	stroke: Stroke,
	path = pathOf(stroke),
	fade = 1,
) {
	const marker = stroke.pen === "marker";
	context.globalAlpha = (marker ? colors.marking : 1) * fade;
	context.fillStyle = fillFor(colors, stroke.pen);
	context.fill(path);
	context.globalAlpha = 1;
}

/** The page: rules, then the ink, with a lassoed selection where it is being dragged to. */
function paintPage(
	canvas: HTMLCanvasElement,
	scene: Scene,
	live: Action | undefined,
) {
	const { view: v, camera: c, strokes: all, selection: chosen } = scene;
	if (v.width === 0) {
		return;
	}
	const { context, u } = prepare(canvas, scene);
	const visibleTop = c.y;
	const visibleBottom = c.y + v.height / u;
	context.fillStyle = scene.colors.rule;
	for (
		let y = Math.ceil(visibleTop / ruleGap) * ruleGap || ruleGap;
		y < visibleBottom;
		y += ruleGap
	) {
		context.fillRect(0, y, pageWidth, 1 / u);
	}
	const shift = live?.kind === "move" ? live.by : undefined;
	const picked = new Set(chosen);
	for (const stroke of paintOrder(all)) {
		const index = all.indexOf(stroke);
		if (shift && picked.has(index)) {
			context.save();
			context.translate(shift[0], shift[1]);
			paintStroke(context, scene.colors, stroke);
			context.restore();
		} else {
			paintStroke(context, scene.colors, stroke);
		}
	}
	paintScrollbar(context, scene, u);
}

/** Where the view is on a page taller than it. */
function paintScrollbar(
	context: CanvasRenderingContext2D,
	{ view: v, camera: c, pageHeight: height, colors }: Scene,
	u: number,
) {
	const seen = v.height / u;
	if (height <= seen + 1) {
		return;
	}
	const ratio = window.devicePixelRatio || 1;
	context.setTransform(ratio, 0, 0, ratio, 0, 0);
	const length = Math.max(24, (v.height * seen) / height);
	const at = ((v.height - length) * c.y) / (height - seen);
	context.globalAlpha = 0.35;
	context.fillStyle = colors.soft;
	context.beginPath();
	context.roundRect(v.width - 6, at + 2, 3, length - 4, 2);
	context.fill();
	context.globalAlpha = 1;
}

/** What the pointer is doing: the stroke being drawn, the lasso, the eraser's trail. */
function paintAction(
	context: CanvasRenderingContext2D,
	colors: Colors,
	live: Action | undefined,
	time: number,
	u: number,
) {
	if (live?.kind === "draw" && live.points.length > 0) {
		paintStroke(
			context,
			colors,
			{ pen: live.pen, points: live.points },
			new Path2D(strokePath([...live.points, ...live.ahead], live.pen, false)),
		);
	} else if (live?.kind === "lasso" && live.loop.length > 2) {
		paintLasso(context, colors, live.loop, u);
	} else if (live?.kind === "erase") {
		paintTrail(context, colors, live, time);
	}
}

function paintLasso(
	context: CanvasRenderingContext2D,
	colors: Colors,
	loop: readonly number[],
	u: number,
) {
	const [start, ...rest] = pairs(loop);
	if (!start) {
		return;
	}
	context.beginPath();
	context.moveTo(start[0], start[1]);
	for (const [x, y] of rest) {
		context.lineTo(x, y);
	}
	context.closePath();
	context.fillStyle = colors.accent;
	context.globalAlpha = 0.06;
	context.fill();
	context.globalAlpha = 1;
	context.setLineDash([6 / u, 5 / u]);
	context.lineWidth = 1.5 / u;
	context.strokeStyle = colors.accent;
	context.stroke();
	context.setLineDash([]);
}

/** The eraser's trail, thinning and fading as it ages; drops what has gone. */
function paintTrail(
	context: CanvasRenderingContext2D,
	colors: Colors,
	live: EraseAction,
	time: number,
) {
	live.trail = live.trail.filter((p) => time - p.at < trailTime);
	if (live.trail.length <= 1) {
		return;
	}
	context.lineCap = "round";
	context.lineJoin = "round";
	context.strokeStyle = colors.soft;
	for (const [q, p] of segments(live.trail)) {
		context.globalAlpha = 0.3 * (1 - (time - p.at) / trailTime);
		context.lineWidth = 2 * eraserReach * (1 - (time - p.at) / trailTime);
		context.beginPath();
		context.moveTo(q.x, q.y);
		context.lineTo(p.x, p.y);
		context.stroke();
	}
	context.globalAlpha = 1;
}

function paintSelection(
	context: CanvasRenderingContext2D,
	colors: Colors,
	chosenBox: Box,
	u: number,
) {
	context.setLineDash([6 / u, 5 / u]);
	context.lineWidth = 1.5 / u;
	context.strokeStyle = colors.accent;
	context.beginPath();
	context.roundRect(
		chosenBox.x,
		chosenBox.y,
		chosenBox.width,
		chosenBox.height,
		8 / u,
	);
	context.stroke();
	context.setLineDash([]);
}

/** Where the tool would touch: the eraser's reach, or a dot of the pen. */
function paintHover(
	context: CanvasRenderingContext2D,
	{ tool: t, color: c, colors }: Scene,
	dot: { x: number; y: number },
	u: number,
) {
	context.beginPath();
	if (t === "eraser") {
		context.arc(dot.x, dot.y, eraserReach, 0, Math.PI * 2);
		context.lineWidth = 1 / u;
		context.strokeStyle = colors.soft;
		context.stroke();
	} else if (t === "pen" || t === "marker") {
		const pen: Pen = t === "marker" ? "marker" : c;
		context.arc(
			dot.x,
			dot.y,
			Math.max(penSize(pen) / 2, 2 / u),
			0,
			Math.PI * 2,
		);
		context.globalAlpha = pen === "marker" ? colors.marking : 0.55;
		context.fillStyle = fillFor(colors, pen);
		context.fill();
		context.globalAlpha = 1;
	}
}

/** The box around the lassoed strokes, where they are being dragged to. */
function selectionBoxOf(
	{ selection: chosen, strokes: all }: Pick<Scene, "selection" | "strokes">,
	live: Action | undefined,
): Box | undefined {
	if (chosen.length === 0) {
		return undefined;
	}
	const b = bounds(
		chosen.map((i) => all[i]).filter((stroke) => stroke !== undefined),
		10,
	);
	if (!b) {
		return undefined;
	}
	const [dx, dy] = live?.kind === "move" ? live.by : [0, 0];
	return { ...b, x: b.x + dx, y: b.y + dy };
}

const inside = (b: Box | undefined, x: number, y: number) =>
	b !== undefined &&
	x >= b.x &&
	x <= b.x + b.width &&
	y >= b.y &&
	y <= b.y + b.height;

/** A finished stroke's change to the page: crossed out ink goes, with the scribble; otherwise it is added. */
function strokeDone(
	live: DrawAction,
	all: readonly Stroke[],
): { strokes: readonly Stroke[]; gone: readonly Stroke[] } {
	const stroke: Stroke = { pen: live.pen, points: compact(live.points) };
	const crossed =
		live.pen !== "marker" && !live.straight
			? scribbledOut(all, stroke.points)
			: undefined;
	if (crossed) {
		return {
			strokes: all.filter((s) => !crossed.includes(s)),
			gone: [...crossed, stroke],
		};
	}
	return { strokes: [...all, thinned(stroke)], gone: [] };
}

/** Every position the pointer passed since the last event. */
function positionsOf(native: PointerEvent): readonly PointerEvent[] {
	const coalesced = native.getCoalescedEvents?.() ?? [];
	// Some browsers give coalesced events a wrong pointer id; their positions are still right.
	return coalesced.length > 0 ? coalesced : [native];
}

const middle = (list: { x: number; y: number }[]) => ({
	x: list.reduce((s, p) => s + p.x, 0) / list.length,
	y: list.reduce((s, p) => s + p.y, 0) / list.length,
});

const spread = (
	list: { x: number; y: number }[],
	m: { x: number; y: number },
) =>
	list.reduce((s, p) => s + Math.hypot(p.x - m.x, p.y - m.y), 0) / list.length;

const quiet = () =>
	typeof matchMedia !== "undefined" &&
	matchMedia("(prefers-reduced-motion: reduce)").matches;

/**
 * A page to write on with a Pencil, a finger or a mouse, made to feel like paper: scribble over
 * ink to cross it out, rest the pen at the end of a line to make it straight, lasso ink to move
 * it, pinch to zoom. The page is `pageWidth` units wide at any size, so writing keeps its place on
 * a phone and on the Mac, and it grows downward as the writing does.
 *
 * Once a Pencil has touched it, fingers pan and zoom and never draw, so a resting palm leaves no
 * marks; before that a single finger draws, and two fingers pan and zoom. A two finger tap undoes
 * and a three finger tap redoes, as in other note apps.
 */
export function InkCanvas({
	strokes,
	onChange,
	tool,
	color,
	readOnly,
	canAdd,
	label,
	onUndo,
	onRedo,
}: InkCanvasProps) {
	const box = useRef<HTMLDivElement>(null);
	const base = useRef<HTMLCanvasElement>(null);
	const top = useRef<HTMLCanvasElement>(null);
	const [view, setView] = useState<View>({ width: 0, height: 0 });
	const [camera, setCamera] = useState<Camera>(startCamera);
	const [selection, setSelection] = useState<readonly number[]>([]);
	const [busy, setBusy] = useState(false);
	const [colors, setColors] = useState<Colors>(startColors);
	// Lassoed strokes are known by index, so another tool or ink added or erased lets them go.
	const selectionFor = `${tool} ${strokes.length}`;
	const [selectedFor, setSelectedFor] = useState(selectionFor);
	if (selectedFor !== selectionFor) {
		setSelectedFor(selectionFor);
		setSelection([]);
	}
	const action = useRef<Action | undefined>(undefined);
	const fingers = useRef<Fingers | undefined>(undefined);
	const hover = useRef<{ x: number; y: number } | undefined>(undefined);
	const fades = useRef<{ stroke: Stroke; at: number }[]>([]);
	const penSeen = useRef<boolean>(false);
	const penLifted = useRef(0);
	const hold = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
	const frame = useRef(0);

	const lowest = strokes.reduce(
		(low, stroke) =>
			stroke.points.reduce(
				(l, n, i) => (i % 3 === 1 ? Math.max(l, n) : l),
				low,
			),
		0,
	);
	const pageHeight = Math.max(
		lowest + roomBelow,
		view.width > 0 ? (view.height * pageWidth) / view.width : 0,
	);
	// The latest values, for pointer handlers and timers that outlive a render.
	const now = useRef({
		strokes,
		camera,
		view,
		pageHeight,
		selection,
		colors,
		tool,
		color,
		readOnly,
		canAdd,
		onChange,
		onUndo,
		onRedo,
	});
	now.current = {
		strokes,
		camera,
		view,
		pageHeight,
		selection,
		colors,
		tool,
		color,
		readOnly,
		canAdd,
		onChange,
		onUndo,
		onRedo,
	};

	useLayoutEffect(() => {
		const element = box.current;
		if (!element) {
			return;
		}
		const observer = new ResizeObserver(() =>
			setView({ width: element.clientWidth, height: element.clientHeight }),
		);
		observer.observe(element);
		const readColors = () => {
			const style = getComputedStyle(element);
			const value = (name: string, fallback: string) =>
				style.getPropertyValue(name).trim() || fallback;
			setColors((old) => ({
				ink: style.color,
				accent: value("--primary", old.accent),
				marker: value("--sun", old.marker),
				rule: value("--line", old.rule),
				soft: value("--soft", old.soft),
				marking: scheme.matches ? 0.32 : 0.45,
			}));
		};
		const scheme = matchMedia("(prefers-color-scheme: dark)");
		readColors();
		scheme.addEventListener("change", readColors);
		return () => {
			observer.disconnect();
			scheme.removeEventListener("change", readColors);
		};
	}, []);

	// The view can grow or the writing shrink: keep looking at the page.
	useEffect(
		() => setCamera((c) => clamp(c, view, pageHeight)),
		[view, pageHeight],
	);
	useEffect(() => () => clearTimeout(hold.current), []);

	const drawBase = (scene: Scene = now.current) => {
		const canvas = base.current;
		if (canvas) {
			paintPage(canvas, scene, action.current);
		}
	};

	/** What moves: the stroke being drawn, the lasso, the eraser's trail, fading ink, the hover dot. */
	const drawTop = (scene: Scene = now.current) => {
		const canvas = top.current;
		if (!canvas || scene.view.width === 0) {
			return;
		}
		const { context, u } = prepare(canvas, scene);
		const time = performance.now();
		fades.current = fades.current.filter((f) => time - f.at < fadeTime);
		for (const fade of fades.current) {
			paintStroke(
				context,
				scene.colors,
				fade.stroke,
				pathOf(fade.stroke),
				1 - (time - fade.at) / fadeTime,
			);
		}
		const live = action.current;
		paintAction(context, scene.colors, live, time, u);
		const chosenBox = selectionBoxOf(scene, live);
		if (chosenBox) {
			paintSelection(context, scene.colors, chosenBox, u);
		}
		const dot = hover.current;
		if (dot && !live && !scene.readOnly) {
			paintHover(context, scene, dot, u);
		}
		const trailing = live?.kind === "erase" && live.trail.length > 0;
		if (fades.current.length > 0 || trailing) {
			frame.current = requestAnimationFrame(() => drawTop());
		}
	};

	/** Paints both canvases on the next frame: `scene`, or what is latest by then. */
	const redraw = (scene?: Scene) => {
		cancelAnimationFrame(frame.current);
		frame.current = requestAnimationFrame(() => {
			const shown = scene ?? now.current;
			drawBase(shown);
			drawTop(shown);
		});
	};
	const redrawTop = () => {
		cancelAnimationFrame(frame.current);
		frame.current = requestAnimationFrame(() => drawTop());
	};

	// Paints again whenever what the page shows changes.
	const repaint = useEffectEvent(redraw);
	useEffect(() => {
		repaint({
			strokes,
			camera,
			view,
			selection,
			pageHeight,
			colors,
			readOnly,
			tool,
			color,
		});
	}, [
		strokes,
		camera,
		view,
		selection,
		pageHeight,
		colors,
		readOnly,
		tool,
		color,
	]);

	const selectionBox = () => selectionBoxOf(now.current, action.current);

	/** Where the pad sits on screen; pointers only reach it while it is mounted. */
	const padRect = () => {
		if (!box.current) {
			throw new Error("the pad is not mounted");
		}
		return box.current.getBoundingClientRect();
	};

	const pageAt = (event: { clientX: number; clientY: number }) => {
		const rect = padRect();
		return toPage(
			now.current.camera,
			now.current.view,
			event.clientX - rect.left,
			event.clientY - rect.top,
		);
	};
	const screenAt = (event: { clientX: number; clientY: number }) => {
		const rect = padRect();
		return { x: event.clientX - rect.left, y: event.clientY - rect.top };
	};

	const moveCamera = (next: (c: Camera) => Camera) =>
		setCamera((c) => {
			const kept = clamp(next(c), now.current.view, now.current.pageHeight);
			now.current.camera = kept;
			return kept;
		});

	const fadeOut = (gone: readonly Stroke[]) => {
		if (quiet()) {
			return;
		}
		const at = performance.now();
		fades.current.push(...gone.map((stroke) => ({ stroke, at })));
	};

	const armHold = () => {
		clearTimeout(hold.current);
		hold.current = setTimeout(() => {
			const live = action.current;
			if (live?.kind !== "draw" || live.straight) {
				return;
			}
			const [x, y] = live.anchor;
			const line = straightened(live.points, x, y);
			if (!line) {
				return;
			}
			live.points = line;
			live.ahead = [];
			live.straight = true;
			redrawTop();
		}, holdTime);
	};

	/** Ends what the pointer was doing, without keeping it. */
	const dropAction = () => {
		action.current = undefined;
		clearTimeout(hold.current);
		setBusy(false);
	};

	const begin = (event: React.PointerEvent) => {
		const [x, y] = pageAt(event);
		const id = event.pointerId;
		if (inside(selectionBox(), x, y)) {
			action.current = { kind: "move", id, from: [x, y], by: [0, 0] };
			setBusy(true);
			return;
		}
		if (now.current.selection.length > 0) {
			setSelection([]);
		}
		if (now.current.readOnly || !startTool(event, x, y)) {
			return;
		}
		setBusy(true);
		redrawTop();
	};

	/** Starts the tool at a page point; false when the page is full and the tool adds ink. */
	const startTool = (event: React.PointerEvent, x: number, y: number) => {
		const { tool: t, color: c } = now.current;
		const id = event.pointerId;
		if (t === "eraser") {
			const left = erase(now.current.strokes, x, y);
			fadeOut(now.current.strokes.filter((s) => !left.includes(s)));
			action.current = {
				kind: "erase",
				id,
				left,
				trail: [{ x, y, at: performance.now() }],
			};
			drawBase();
			return true;
		}
		if (t === "lasso") {
			action.current = { kind: "lasso", id, loop: [x, y] };
			return true;
		}
		if (!now.current.canAdd) {
			return false;
		}
		const pen: Pen = t === "marker" ? "marker" : c;
		action.current = {
			kind: "draw",
			id,
			pen,
			points: [
				x,
				y,
				event.pointerType === "pen" ? event.pressure || 0.5 : 0.55,
			],
			ahead: [],
			at: event.timeStamp,
			straight: false,
			anchor: [x, y],
		};
		armHold();
		return true;
	};

	/** Adds one pointer position to the stroke being drawn, and snaps it straight once the pen rests. */
	const drawTo = (live: DrawAction, each: PointerEvent, pen: boolean) => {
		const [x, y] = pageAt(each);
		if (live.straight) {
			// A stroke of a single point has no line to straighten, so it stays as it is.
			live.points = straightened(live.points, x, y, false) ?? live.points;
		} else {
			const last = lastPoint(live.points);
			// A stroke starts with its first point, so this holds; without one there is nothing to extend.
			if (!last) {
				return;
			}
			const step = Math.hypot(x - last.x, y - last.y);
			if (step < 0.5) {
				return;
			}
			const pressure = pen
				? each.pressure || 0.5
				: last.pressure * 0.6 +
					speedPressure(step / Math.max(1, each.timeStamp - live.at)) * 0.4;
			live.points.push(x, y, pressure);
			live.at = each.timeStamp;
		}
		restFrom(live, x, y);
	};

	/** Resting counts from the last real move, so a shaky hand still snaps. */
	const restFrom = (live: DrawAction, x: number, y: number) => {
		if (
			Math.hypot(x - live.anchor[0], y - live.anchor[1]) *
				unit(now.current.camera, now.current.view) >
			4
		) {
			live.anchor = [x, y];
			if (!live.straight) {
				armHold();
			}
		}
	};

	const followDraw = (
		live: DrawAction,
		events: readonly PointerEvent[],
		native: PointerEvent,
		pen: boolean,
	) => {
		for (const each of events) {
			drawTo(live, each, pen);
		}
		const pressure = live.points.at(-1);
		live.ahead =
			live.straight || pressure === undefined
				? []
				: (native.getPredictedEvents?.() ?? []).flatMap((p) => [
						...pageAt(p),
						pressure,
					]);
	};

	const followErase = (live: EraseAction, events: readonly PointerEvent[]) => {
		for (const each of events) {
			const [x, y] = pageAt(each);
			const left = erase(live.left, x, y);
			if (left.length !== live.left.length) {
				fadeOut(live.left.filter((s) => !left.includes(s)));
				live.left = left;
				drawBase();
			}
			live.trail.push({ x, y, at: performance.now() });
		}
	};

	const follow = (event: React.PointerEvent) => {
		const live = action.current;
		if (!live || live.id !== event.pointerId) {
			return;
		}
		const native = event.nativeEvent;
		const events = positionsOf(native);
		if (live.kind === "draw") {
			followDraw(live, events, native, event.pointerType === "pen");
		} else if (live.kind === "erase") {
			followErase(live, events);
		} else if (live.kind === "lasso") {
			for (const each of events) {
				live.loop.push(...pageAt(each));
			}
		} else {
			const [x, y] = pageAt(native);
			live.by = [x - live.from[0], y - live.from[1]];
			drawBase();
		}
		redrawTop();
	};

	/** Keeps what a finished action did to the page. */
	const keep = (live: Action) => {
		const { strokes: all, onChange: change, selection: chosen } = now.current;
		if (live.kind === "draw") {
			const done = strokeDone(live, all);
			fadeOut(done.gone);
			change(done.strokes);
		} else if (live.kind === "erase") {
			if (live.left.length !== all.length) {
				change(live.left);
			}
		} else if (live.kind === "lasso") {
			setSelection(lassoed(all, live.loop));
		} else if (live.by[0] !== 0 || live.by[1] !== 0) {
			const picked = new Set(chosen);
			change(
				all.map((s, i) =>
					picked.has(i) ? moved(s, live.by[0], live.by[1]) : s,
				),
			);
		}
	};

	const finish = (event: React.PointerEvent, cancelled = false) => {
		const live = action.current;
		if (!live || live.id !== event.pointerId) {
			return;
		}
		dropAction();
		if (event.pointerType === "pen") {
			penLifted.current = performance.now();
		}
		if (!cancelled) {
			keep(live);
		}
		redraw();
	};

	/** A finger while a Pencil is drawing or just lifted: the palm resting on the page. */
	const isPalm = () =>
		penSeen.current &&
		(action.current !== undefined ||
			performance.now() - penLifted.current < palmTime);

	/** Fingers pan and pinch; a quick tap with two fingers undoes, with three redoes. */
	const fingerDown = (event: React.PointerEvent) => {
		const at = screenAt(event);
		const live = action.current;
		if (!fingers.current) {
			fingers.current = {
				at: new Map(),
				started: event.timeStamp,
				most: 0,
				travel: 0,
				gesture: false,
			};
		}
		const hand = fingers.current;
		if (isPalm()) {
			if (hand.at.size === 0) {
				fingers.current = undefined;
			}
			return;
		}
		hand.at.set(event.pointerId, at);
		hand.most = Math.max(hand.most, hand.at.size);
		if (hand.at.size >= 2 || penSeen.current || now.current.readOnly) {
			// A second finger right after the first means a gesture, not a stroke.
			if (live && live.kind !== "move" && !penSeen.current) {
				dropAction();
				redraw();
			}
			hand.gesture = true;
			return;
		}
		begin(event);
	};

	const fingerMove = (event: React.PointerEvent) => {
		const hand = fingers.current;
		const before = hand?.at.get(event.pointerId);
		if (!(hand && before)) {
			return;
		}
		if (!hand.gesture) {
			follow(event);
			return;
		}
		const after = screenAt(event);
		const points = [...hand.at.values()];
		const oldMiddle = middle(points);
		const oldSpread = spread(points, oldMiddle);
		hand.at.set(event.pointerId, after);
		const next = [...hand.at.values()];
		const newMiddle = middle(next);
		const newSpread = spread(next, newMiddle);
		hand.travel += Math.hypot(after.x - before.x, after.y - before.y);
		moveCamera((c) => {
			const panned = panBy(
				c,
				now.current.view,
				newMiddle.x - oldMiddle.x,
				newMiddle.y - oldMiddle.y,
			);
			return next.length >= 2 && oldSpread > 0
				? zoomAround(
						panned,
						now.current.view,
						c.zoom * (newSpread / oldSpread),
						newMiddle.x,
						newMiddle.y,
					)
				: panned;
		});
	};

	const fingerUp = (event: React.PointerEvent, cancelled: boolean) => {
		const hand = fingers.current;
		if (!hand?.at.has(event.pointerId)) {
			return;
		}
		hand.at.delete(event.pointerId);
		if (!hand.gesture) {
			finish(event, cancelled);
		}
		if (hand.at.size > 0) {
			return;
		}
		fingers.current = undefined;
		const tap =
			hand.gesture &&
			!cancelled &&
			event.timeStamp - hand.started < 300 &&
			hand.travel < 12;
		if (tap && hand.most === 2) {
			now.current.onUndo();
		} else if (tap && hand.most === 3) {
			now.current.onRedo();
		}
	};

	const down = (event: React.PointerEvent<HTMLCanvasElement>) => {
		if (event.target !== top.current) {
			return;
		}
		if (event.pointerType === "touch") {
			fingerDown(event);
			return;
		}
		if (event.button !== 0 || action.current) {
			return;
		}
		if (event.pointerType === "pen") {
			penSeen.current = true;
		}
		try {
			// Keeps the stroke going when the pen slips past the edge; a pointer that already lifted cannot be captured.
			event.currentTarget.setPointerCapture(event.pointerId);
		} catch {
			// Drawing works without it.
		}
		event.preventDefault();
		hover.current = undefined;
		begin(event);
	};
	const move = (event: React.PointerEvent<HTMLCanvasElement>) => {
		if (event.pointerType === "touch") {
			fingerMove(event);
			return;
		}
		if (!action.current && event.buttons === 0) {
			const [x, y] = pageAt(event);
			hover.current = { x, y };
			redrawTop();
			return;
		}
		follow(event);
	};
	const end = (
		event: React.PointerEvent<HTMLCanvasElement>,
		cancelled: boolean,
	) => {
		if (event.pointerType === "touch") {
			fingerUp(event, cancelled);
		} else {
			finish(event, cancelled);
		}
	};
	const up = (event: React.PointerEvent<HTMLCanvasElement>) =>
		end(event, false);
	const cancel = (event: React.PointerEvent<HTMLCanvasElement>) =>
		end(event, true);
	const leave = () => {
		if (!hover.current) {
			return;
		}
		hover.current = undefined;
		redrawTop();
	};

	// Scrolling and pinching with a trackpad or a mouse wheel; React cannot stop a page from scrolling with its own wheel handler.
	const moveCameraBy = useEffectEvent(moveCamera);
	useEffect(() => {
		const element = box.current;
		if (!element) {
			return;
		}
		const wheel = (event: WheelEvent) => {
			event.preventDefault();
			const rect = element.getBoundingClientRect();
			if (event.ctrlKey) {
				moveCameraBy((c) =>
					zoomAround(
						c,
						now.current.view,
						c.zoom * Math.exp(-event.deltaY * 0.01),
						event.clientX - rect.left,
						event.clientY - rect.top,
					),
				);
			} else {
				moveCameraBy((c) =>
					panBy(c, now.current.view, -event.deltaX, -event.deltaY),
				);
			}
		};
		// Safari reports a trackpad pinch as gesture events; a touch pinch arrives as pointers instead.
		let pinchFrom = 1;
		const gesture = (event: Event) => {
			event.preventDefault();
			if (fingers.current) {
				return;
			}
			const pinch = event as Event & {
				scale: number;
				clientX: number;
				clientY: number;
			};
			const rect = element.getBoundingClientRect();
			if (event.type === "gesturestart") {
				pinchFrom = now.current.camera.zoom;
			} else {
				moveCameraBy((c) =>
					zoomAround(
						c,
						now.current.view,
						pinchFrom * pinch.scale,
						pinch.clientX - rect.left,
						pinch.clientY - rect.top,
					),
				);
			}
		};
		element.addEventListener("wheel", wheel, { passive: false });
		for (const type of ["gesturestart", "gesturechange"]) {
			element.addEventListener(type, gesture);
		}
		return () => {
			element.removeEventListener("wheel", wheel);
			for (const type of ["gesturestart", "gesturechange"]) {
				element.removeEventListener(type, gesture);
			}
		};
	}, []);

	const removeChosen = () => {
		const picked = new Set(selection);
		fadeOut(strokes.filter((_, i) => picked.has(i)));
		onChange(strokes.filter((_, i) => !picked.has(i)));
		redrawTop();
	};

	const keys = (event: React.KeyboardEvent) => {
		if (selection.length === 0) {
			return;
		}
		if (event.key === "Backspace" || event.key === "Delete") {
			event.preventDefault();
			removeChosen();
		} else if (event.key === "Escape") {
			setSelection([]);
		}
	};

	const ratio = globalThis.devicePixelRatio || 1;
	const chosenBox = busy ? undefined : selectionBox();
	const u = unit(camera, view);
	return (
		// biome-ignore lint/a11y/noStaticElementInteractions lint/a11y/noNoninteractiveElementInteractions: keys bubble up from the focusable live canvas and the buttons inside; the container never takes focus itself
		<div
			ref={box}
			className="ink"
			data-tool={tool}
			data-read-only={readOnly || undefined}
			onKeyDown={keys}
		>
			{(
				[
					["page", base],
					["live", top],
				] as const
			).map(([name, ref], i) => (
				<canvas
					key={name}
					ref={ref}
					className={i === 0 ? "ink-page" : "ink-live"}
					{...(i === 1
						? {
								role: "img",
								"aria-label": label,
								tabIndex: selection.length > 0 ? 0 : -1,
							}
						: { "aria-hidden": true })}
					width={Math.round(view.width * ratio)}
					height={Math.round(view.height * ratio)}
					style={{ width: view.width, height: view.height }}
					{...(i === 1
						? {
								onPointerDown: down,
								onPointerMove: move,
								onPointerUp: up,
								onPointerCancel: cancel,
								onPointerLeave: leave,
							}
						: {})}
				/>
			))}
			{camera.zoom > 1.05 && (
				<button
					type="button"
					className="ink-zoom"
					onClick={() => moveCamera((c) => ({ x: 0, y: c.y, zoom: 1 }))}
					title="Show the whole width"
				>
					{Math.round(camera.zoom * 100)}%
				</button>
			)}
			{chosenBox !== undefined && (
				<div
					className="ink-chosen"
					style={{
						left: Math.min(
							view.width - 90,
							Math.max(4, (chosenBox.x - camera.x) * u),
						),
						top: Math.max(4, (chosenBox.y - camera.y) * u - 40),
					}}
				>
					<button type="button" className="pad-tool" onClick={removeChosen}>
						Delete
					</button>
				</div>
			)}
		</div>
	);
}

export type InkTool = "pen" | "marker" | "eraser" | "lasso";
