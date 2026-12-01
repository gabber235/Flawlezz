/**
 * Film tools for the showcase: what a video editor would do to a screen recording, done while
 * Playwright films it. A curtain keeps the film blank until the scene is set, a camera zooms the
 * page onto what matters, and a drawn pointer shows the learner's hand, since Playwright films no
 * cursor. None of it changes the app: the camera scales the page as a whole, and clicks still land.
 */
import { expect, type Locator, type Page } from "@playwright/test";

/** How far the camera zooms in at most, so the film stays sharp. */
const closest = 1.8;
/** Room the camera leaves around what it shows, in page pixels. */
const cameraRoom = 24;
/** How long the camera takes to move, in milliseconds. */
const cameraMove = 600;
/** How long the film takes to fade in once the curtain opens, in milliseconds. */
const curtainFade = 500;

/**
 * Keeps the film blank from the first frame until `openCurtain`, so it can open on a conversation
 * already going instead of the welcome. Fearlezz cuts blank frames from a film's start. Call it
 * before the scene opens; only the top page hides, not the visuals' frames.
 */
export async function closeCurtain(page: Page): Promise<void> {
	await page.addInitScript(() => {
		if (window !== window.top) {
			return;
		}
		// Added to the head once it is parsed (a style added earlier is dropped with the parse);
		// until then the page has drawn nothing yet.
		document.addEventListener("DOMContentLoaded", () => {
			const curtain = document.createElement("style");
			curtain.id = "film-curtain";
			curtain.textContent = "body > * { opacity: 0 !important; }";
			document.head.append(curtain);
		});
	});
}

/** Fades the film out, as a cut to a later moment. */
export async function dropCurtain(page: Page): Promise<void> {
	await page.evaluate((fade) => {
		const curtain = document.getElementById("film-curtain");
		if (curtain) {
			curtain.textContent = `body > * { opacity: 0 !important; transition: opacity ${fade}ms ease-in; }`;
		}
	}, curtainFade);
	await page.waitForTimeout(curtainFade);
}

/** Fades the film in on what the page shows now. */
export async function openCurtain(page: Page): Promise<void> {
	await page.evaluate((fade) => {
		const curtain = document.getElementById("film-curtain");
		if (curtain) {
			curtain.textContent = `body > * { opacity: 1; transition: opacity ${fade}ms ease-out; }`;
		}
	}, curtainFade);
	await page.waitForTimeout(curtainFade);
}

/** A box on the page, as Playwright measures one. */
export interface Box {
	x: number;
	y: number;
	width: number;
	height: number;
}

/**
 * Where the open visual's picture is drawn on the page: its svg fills the pane, and the drawing
 * keeps its own proportions in the middle of it.
 */
export async function drawing(page: Page): Promise<Box> {
	const pane = page.locator(".visual-pane iframe");
	const frame = await pane.boundingBox();
	expect(frame, "the visual's pane is open").not.toBeNull();
	// The frame is measured through the camera's zoom, the drawing inside it is not.
	const zoom =
		(frame?.width ?? 0) /
		(await pane.evaluate((element: HTMLElement) => element.offsetWidth));
	const inner = await page
		.frameLocator(".visual-pane iframe")
		.locator("svg.kit-picture")
		.evaluate((svg: SVGSVGElement) => {
			const box = svg.getBoundingClientRect();
			const { width, height } = svg.viewBox.baseVal;
			const scale = Math.min(box.width / width, box.height / height);
			return {
				x: box.x + (box.width - width * scale) / 2,
				y: box.y + (box.height - height * scale) / 2,
				width: width * scale,
				height: height * scale,
			};
		});
	return {
		x: (frame?.x ?? 0) + inner.x * zoom,
		y: (frame?.y ?? 0) + inner.y * zoom,
		width: inner.width * zoom,
		height: inner.height * zoom,
	};
}

/**
 * Points the film's camera at `targets`: the page zooms in until they fill the frame (at most
 * `closest`), and with no targets it zooms back out. Only the film sees this; it scales the page
 * the way a video editor would, so the app itself is unchanged and clicks still land.
 */
export async function camera(
	page: Page,
	...targets: (Locator | Box)[]
): Promise<void> {
	const boxes = (
		await Promise.all(
			targets.map((target) =>
				"boundingBox" in target ? target.boundingBox() : target,
			),
		)
	).filter((box) => box !== null);
	await page.evaluate(
		({ boxes: seen, closest: most, room, move }) => {
			const root = document.documentElement;
			// The boxes are measured through the current zoom, so undo it first.
			const now = new DOMMatrix(getComputedStyle(root).transform);
			const unzoom = (x: number, y: number): [number, number] => [
				(x - now.e) / now.a,
				(y - now.f) / now.d,
			];
			const width = innerWidth;
			const height = innerHeight;
			let zoom = 1;
			let x = 0;
			let y = 0;
			if (seen.length > 0) {
				const corners = seen.flatMap((b) => [
					unzoom(b.x, b.y),
					unzoom(b.x + b.width, b.y + b.height),
				]);
				const left = Math.min(...corners.map(([cx]) => cx)) - room;
				const right = Math.max(...corners.map(([cx]) => cx)) + room;
				const top = Math.min(...corners.map(([, cy]) => cy)) - room;
				const bottom = Math.max(...corners.map(([, cy]) => cy)) + room;
				zoom = Math.max(
					1,
					Math.min(most, width / (right - left), height / (bottom - top)),
				);
				// Centre what it shows, but never past the edge of the page.
				x = Math.min(
					0,
					Math.max(
						width - zoom * width,
						width / 2 - (zoom * (left + right)) / 2,
					),
				);
				y = Math.min(
					0,
					Math.max(
						height - zoom * height,
						height / 2 - (zoom * (top + bottom)) / 2,
					),
				);
			}
			// The camera moves frame by frame: its centre travels straight and its zoom changes at an
			// even rate, so what it looks at stays steady while the frame grows or shrinks. A CSS
			// transition would ease the shift and the zoom apart, and the subject would swing away.
			const from = {
				zoom: now.a,
				x: (width / 2 - now.e) / now.a,
				y: (height / 2 - now.f) / now.a,
			};
			const to = {
				zoom,
				x: (width / 2 - x) / zoom,
				y: (height / 2 - y) / zoom,
			};
			// A bigger change of zoom takes a little longer, as a camera operator would take it.
			const frames = Math.round(
				(move / 16.7) * (1 + Math.abs(Math.log(to.zoom / from.zoom)) / 2),
			);
			root.style.transformOrigin = "0 0";
			root.style.transition = "none";
			const place = (t: number) => {
				const eased = t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
				const z = from.zoom * (to.zoom / from.zoom) ** eased;
				const cx = from.x + (to.x - from.x) * eased;
				const cy = from.y + (to.y - from.y) * eased;
				const tx = Math.min(0, Math.max(width - z * width, width / 2 - z * cx));
				const ty = Math.min(
					0,
					Math.max(height - z * height, height / 2 - z * cy),
				);
				root.style.transform = `translate(${tx}px, ${ty}px) scale(${z})`;
				// The drawn pointer keeps its size while the page zooms around it.
				const hand = document.getElementById("film-pointer");
				if (hand) {
					hand.style.transform = `translate(${hand.dataset.x}px, ${hand.dataset.y}px) scale(${1 / z})`;
				}
			};
			return new Promise<void>((done) => {
				let frame = 0;
				const step = () => {
					frame += 1;
					place(Math.min(1, frame / frames));
					if (frame < frames) {
						requestAnimationFrame(step);
					} else {
						done();
					}
				};
				requestAnimationFrame(step);
			});
		},
		{ boxes, closest, room: cameraRoom, move: cameraMove },
	);
}

/** Spike: the same camera, but it zooms document.body instead of the root element. */
export async function cameraOnBody(
	page: Page,
	...targets: (Locator | Box)[]
): Promise<void> {
	const boxes = (
		await Promise.all(
			targets.map((target) =>
				"boundingBox" in target ? target.boundingBox() : target,
			),
		)
	).filter((box) => box !== null);
	await page.evaluate(
		({ boxes: seen, closest: most, room, move }) => {
			const root = document.body;
			// The boxes are measured through the current zoom, so undo it first.
			const now = new DOMMatrix(getComputedStyle(root).transform);
			const unzoom = (x: number, y: number): [number, number] => [
				(x - now.e) / now.a,
				(y - now.f) / now.d,
			];
			const width = innerWidth;
			const height = innerHeight;
			let zoom = 1;
			let x = 0;
			let y = 0;
			if (seen.length > 0) {
				const corners = seen.flatMap((b) => [
					unzoom(b.x, b.y),
					unzoom(b.x + b.width, b.y + b.height),
				]);
				const left = Math.min(...corners.map(([cx]) => cx)) - room;
				const right = Math.max(...corners.map(([cx]) => cx)) + room;
				const top = Math.min(...corners.map(([, cy]) => cy)) - room;
				const bottom = Math.max(...corners.map(([, cy]) => cy)) + room;
				zoom = Math.max(
					1,
					Math.min(most, width / (right - left), height / (bottom - top)),
				);
				// Centre what it shows, but never past the edge of the page.
				x = Math.min(
					0,
					Math.max(
						width - zoom * width,
						width / 2 - (zoom * (left + right)) / 2,
					),
				);
				y = Math.min(
					0,
					Math.max(
						height - zoom * height,
						height / 2 - (zoom * (top + bottom)) / 2,
					),
				);
			}
			// The camera moves frame by frame: its centre travels straight and its zoom changes at an
			// even rate, so what it looks at stays steady while the frame grows or shrinks. A CSS
			// transition would ease the shift and the zoom apart, and the subject would swing away.
			const from = {
				zoom: now.a,
				x: (width / 2 - now.e) / now.a,
				y: (height / 2 - now.f) / now.a,
			};
			const to = {
				zoom,
				x: (width / 2 - x) / zoom,
				y: (height / 2 - y) / zoom,
			};
			// A bigger change of zoom takes a little longer, as a camera operator would take it.
			const frames = Math.round(
				(move / 16.7) * (1 + Math.abs(Math.log(to.zoom / from.zoom)) / 2),
			);
			root.style.transformOrigin = "0 0";
			root.style.transition = "none";
			const place = (t: number) => {
				const eased = t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
				const z = from.zoom * (to.zoom / from.zoom) ** eased;
				const cx = from.x + (to.x - from.x) * eased;
				const cy = from.y + (to.y - from.y) * eased;
				const tx = Math.min(0, Math.max(width - z * width, width / 2 - z * cx));
				const ty = Math.min(
					0,
					Math.max(height - z * height, height / 2 - z * cy),
				);
				root.style.transform = `translate(${tx}px, ${ty}px) scale(${z})`;
				// The drawn pointer keeps its size while the page zooms around it.
				const hand = document.getElementById("film-pointer");
				if (hand) {
					hand.style.transform = `translate(${hand.dataset.x}px, ${hand.dataset.y}px) scale(${1 / z})`;
				}
			};
			return new Promise<void>((done) => {
				let frame = 0;
				const step = () => {
					frame += 1;
					place(Math.min(1, frame / frames));
					if (frame < frames) {
						requestAnimationFrame(step);
					} else {
						done();
					}
				};
				requestAnimationFrame(step);
			});
		},
		{ boxes, closest, room: cameraRoom, move: cameraMove },
	);
}

/** How long the drawn pointer takes to glide to where the learner reaches, in milliseconds. */
const reach = 700;
/** Steps a drag of the pointer is cut into, so the film shows the picture follow the hand. */
const dragFrames = 40;
/** Milliseconds a drag of the pointer takes from grab to release. */
const dragTime = 2800;

/**
 * Moves the film's pointer to `x`, `y` on the screen, gliding there over `glide` milliseconds.
 * Playwright films no cursor, so this draws one: a viewer sees the learner's hand do what the
 * mouse does. It stays the same size whatever the camera's zoom.
 */
export async function point(
	page: Page,
	x: number,
	y: number,
	glide: number,
): Promise<void> {
	await page.evaluate(
		({ x: toX, y: toY, glide: time }) => {
			let hand = document.getElementById("film-pointer");
			if (!hand) {
				hand = document.createElement("div");
				hand.id = "film-pointer";
				// A phone is touched, so it gets a fingertip; a computer gets an arrow.
				hand.innerHTML =
					"ontouchstart" in window
						? '<svg width="44" height="44" viewBox="0 0 44 44" style="translate: -22px -22px"><circle cx="22" cy="22" r="18" fill="rgba(20,20,20,0.28)" stroke="rgba(255,255,255,0.85)" stroke-width="2.5"/></svg>'
						: '<svg width="34" height="34" viewBox="0 0 24 24"><path d="M4 2 L4 19 L8.6 14.8 L11.7 21.4 L14.6 20.1 L11.6 13.6 L18 13.6 Z" fill="#111" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/></svg>';
				Object.assign(hand.style, {
					position: "fixed",
					left: "0",
					top: "0",
					zIndex: "2147483647",
					pointerEvents: "none",
					transformOrigin: "0 0",
				});
				document.body.append(hand);
			}
			// The pointer lives on the zoomed page, so it is placed in the page's own pixels.
			const now = new DOMMatrix(
				getComputedStyle(document.documentElement).transform,
			);
			hand.style.transition = time
				? `transform ${time}ms cubic-bezier(0.4, 0, 0.2, 1)`
				: "none";
			hand.dataset.x = String((toX - now.e) / now.a);
			hand.dataset.y = String((toY - now.f) / now.d);
			hand.style.transform = `translate(${hand.dataset.x}px, ${hand.dataset.y}px) scale(${1 / now.a})`;
		},
		{ x, y, glide },
	);
	await page.waitForTimeout(glide);
	await page.mouse.move(x, y);
}

/** Where the open visual's slider is, and where its handle sits for a value. */
async function sliderTrack(page: Page) {
	const slider = page
		.frameLocator(".visual-pane iframe")
		.locator(".kit-slider");
	const box = await slider.boundingBox();
	expect(box, "the visual has a slider").not.toBeNull();
	const range = await slider.evaluate((input: HTMLInputElement) => ({
		min: Number(input.min),
		max: Number(input.max),
		value: Number(input.value),
	}));
	// The handle travels the track inside half a handle's width at each end.
	const inset = 9;
	const at = (value: number) => ({
		x:
			(box?.x ?? 0) +
			inset +
			(((box?.width ?? 0) - 2 * inset) * (value - range.min)) /
				(range.max - range.min),
		y: (box?.y ?? 0) + (box?.height ?? 0) / 2,
	});
	return { range, at };
}

/** Reaches for the open visual's slider handle with the pointer, ready to drag it. */
export async function reachSlider(page: Page): Promise<void> {
	const { range, at } = await sliderTrack(page);
	const handle = at(range.value);
	await point(page, handle.x, handle.y, reach);
}

/** Drags the open visual's slider handle with the pointer to `value`, as a learner's hand would. */
export async function dragSlider(page: Page, value: number): Promise<void> {
	const { range, at } = await sliderTrack(page);
	const from = at(range.value);
	const to = at(value);
	await point(page, from.x, from.y, 0);
	await page.mouse.down();
	for (let frame = 1; frame <= dragFrames; frame++) {
		// Slow in and slow out, as a hand speeds up and settles.
		const t = frame / dragFrames;
		const eased = t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
		// biome-ignore lint/performance/noAwaitInLoops: each step of the drag must land before the next, as a hand moves
		await point(page, from.x + (to.x - from.x) * eased, from.y, 0);
		await page.waitForTimeout(dragTime / dragFrames);
	}
	await page.mouse.up();
}

/** How long a press of the pointer lasts, in milliseconds, so the film shows the click. */
const pressTime = 140;

/**
 * Reaches for `target` with the pointer and clicks it, with a small press a viewer can see.
 * `twice` double clicks, as a learner selects a word.
 */
export async function press(
	page: Page,
	target: Locator,
	{ twice = false }: { twice?: boolean } = {},
): Promise<void> {
	const box = await target.boundingBox();
	expect(box, "what the pointer reaches for is on screen").not.toBeNull();
	await point(
		page,
		(box?.x ?? 0) + (box?.width ?? 0) / 2,
		(box?.y ?? 0) + (box?.height ?? 0) / 2,
		reach,
	);
	const squeeze = (scale: number) =>
		page.evaluate((by) => {
			const hand = document.getElementById("film-pointer");
			if (hand) {
				hand.style.scale = String(by);
			}
		}, scale);
	await squeeze(0.85);
	await page.mouse.click(
		(box?.x ?? 0) + (box?.width ?? 0) / 2,
		(box?.y ?? 0) + (box?.height ?? 0) / 2,
		{ clickCount: twice ? 2 : 1, delay: pressTime },
	);
	await squeeze(1);
}

/** A point in the open visual's drawing units, as the scene's code places things. */
export type DrawingPoint = [x: number, y: number];

/** Turns points in the open visual's drawing units into points on the screen. */
async function onScreen(page: Page) {
	const box = await drawing(page);
	const [width, height] = await page
		.frameLocator(".visual-pane iframe")
		.locator("svg.kit-picture")
		.evaluate((svg: SVGSVGElement) => [
			svg.viewBox.baseVal.width,
			svg.viewBox.baseVal.height,
		]);
	return ([x, y]: DrawingPoint) => ({
		x: box.x + (x * box.width) / width,
		y: box.y + (y * box.height) / height,
	});
}

/** Where the centre of the handle drawn with `key` is, in drawing units. */
function handleAt(page: Page, key: string): Promise<DrawingPoint> {
	return page
		.frameLocator(".visual-pane iframe")
		.locator(`[data-key="${key}"]`)
		.evaluate((node: SVGGraphicsElement) => {
			const box = node.getBBox();
			return [box.x + box.width / 2, box.y + box.height / 2] as DrawingPoint;
		});
}

/** Reaches for the handle drawn with `key` in the open visual, ready to drag it. */
export async function reachHandle(page: Page, key: string): Promise<void> {
	const at = await onScreen(page);
	const { x, y } = at(await handleAt(page, key));
	await point(page, x, y, reach);
}

/**
 * Drags the handle drawn with `key` along `path` (points in drawing units), as a learner's hand
 * moves something in the picture itself. The hand travels the path at an even pace that eases in
 * and out, so a path can curve, overshoot and come back.
 */
export async function dragHandle(
	page: Page,
	key: string,
	path: DrawingPoint[],
	time = dragTime,
): Promise<void> {
	const at = await onScreen(page);
	const first = await handleAt(page, key);
	// Each leg of the path, from where the hand is to the next point.
	const legs = path.map((to, i) => {
		const from = path[i - 1] ?? first;
		return { from, to, length: Math.hypot(to[0] - from[0], to[1] - from[1]) };
	});
	const total = legs.reduce((sum, leg) => sum + leg.length, 0);
	/** The point a share `t` of the way along the whole path. */
	const along = (t: number): DrawingPoint => {
		let left = t * total;
		for (const { from, to, length } of legs) {
			if (left <= length) {
				const k = length === 0 ? 1 : left / length;
				return [
					from[0] + (to[0] - from[0]) * k,
					from[1] + (to[1] - from[1]) * k,
				];
			}
			left -= length;
		}
		return path.at(-1) ?? first;
	};
	const start = at(first);
	await point(page, start.x, start.y, 0);
	await page.mouse.down();
	const frames = Math.round((dragFrames * time) / dragTime);
	for (let frame = 1; frame <= frames; frame++) {
		const t = frame / frames;
		const eased = t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
		const { x, y } = at(along(eased));
		// biome-ignore lint/performance/noAwaitInLoops: each step of the drag must land before the next, as a hand moves
		await point(page, x, y, 0);
		await page.waitForTimeout(time / frames);
	}
	await page.mouse.up();
}
