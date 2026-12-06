import { expect, type Locator, type Page } from "@playwright/test";
import {
	filmed,
	type Layout,
	openScene,
	restPointer,
	say,
	settled,
	still,
	test,
} from "./stage.ts";
import { moving } from "./timeline.ts";

test("a signed in learner is welcomed by the tutor", async ({ page }) => {
	await openScene(page, "welcome");
	await expect(
		page.getByRole("textbox", { name: "Message to the tutor" }),
	).toBeVisible();
	await still(page, "welcome.png");
});

test("the tutor's reply shows lists and math", async ({ page }) => {
	await openScene(page, "reply");
	await say(page, "What is a standard error?");
	await expect(page.getByText("four times as many samples")).toBeVisible();
	await expect(page.locator(".katex-display")).toBeVisible();
	await still(page, "reply.png");
});

test("a visual sits between the tutor's words", async ({ page }) => {
	await openScene(page, "visual");
	await say(page, "Show me where averages land.");
	await expect(page.getByText("Step through it")).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("they cluster near 3.5")).toBeVisible();
	await still(page, "visual.png");
});

const visualCardName = /Averages of dice/;

interface VisualMotionSample {
	readonly slotSizes: number[];
	readonly paneSizes: number[];
	readonly sawClosing: boolean;
	readonly sawTransition: boolean;
}

/** Samples slot and pane sizes across animation frames until unmount or `limitMs`. */
function sampleVisualMotion(
	page: Page,
	axis: "width" | "height",
	options: { readonly untilUnmount: boolean; readonly limitMs: number },
): Promise<VisualMotionSample> {
	return page.evaluate(
		({ dim, untilUnmount, limitMs }) =>
			new Promise<VisualMotionSample>((resolve) => {
				const slotEl = document.querySelector(".visual-slot");
				const convEl = document.querySelector(".conversation");
				const slotSizes: number[] = [];
				const paneSizes: number[] = [];
				let sawClosing = false;
				let sawTransition = false;
				const deadline = performance.now() + limitMs;
				const hasRunning = () =>
					convEl
						?.getAnimations()
						.some((animation) => animation.playState === "running") ?? false;
				const record = (paneEl: Element | null) => {
					const slotSize = slotEl?.getBoundingClientRect()[dim];
					if (slotSize !== undefined) {
						slotSizes.push(slotSize);
					}
					if (paneEl) {
						paneSizes.push(paneEl.getBoundingClientRect()[dim]);
						sawClosing ||= paneEl.hasAttribute("data-closing");
					}
					sawTransition ||= hasRunning();
				};
				const tick = () => {
					const paneEl = document.querySelector(".visual-pane");
					record(paneEl);
					const done =
						(untilUnmount && !paneEl) || performance.now() > deadline;
					if (done) {
						resolve({ slotSizes, paneSizes, sawClosing, sawTransition });
					} else {
						requestAnimationFrame(tick);
					}
				};
				requestAnimationFrame(tick);
			}),
		{ dim: axis, ...options },
	);
}

test("the visual panel glides open and closed, cancels close on reopen, and respects reduced motion", async ({
	page,
	layout,
}) => {
	await openScene(page, "visual");
	await say(page, "Show me where averages land.");
	await expect(page.getByText("Step through it")).toBeVisible();
	await settled(page);

	const pane = page.locator(".visual-pane");
	const slot = page.locator(".visual-slot");
	const close = page.getByRole("button", { name: "Put the visual away" });
	const showAgain = page.getByRole("button", { name: visualCardName });
	const axis = layout === "phone" ? "height" : "width";

	const openSlot = await slot.boundingBox();
	const openPane = await pane.boundingBox();
	expect(openSlot?.[axis]).toBeGreaterThan(200);
	expect(openPane?.[axis]).toBeGreaterThan(200);

	// Close: sample slot and pane sizes across animation frames until unmount.
	const closeSamples = sampleVisualMotion(page, axis, {
		untilUnmount: true,
		limitMs: 1500,
	});
	await close.click();
	const closed = await closeSamples;
	expect(closed.sawClosing).toBe(true);
	expect(closed.sawTransition).toBe(true);
	expect(
		closed.slotSizes.some(
			(size) => size > 1 && openSlot !== null && size < openSlot[axis] - 1,
		),
	).toBe(true);
	// The pane stays at its target size while the slot clips it away, instead of squishing.
	for (const size of closed.paneSizes) {
		expect(Math.abs(size - (openPane?.[axis] ?? 0))).toBeLessThan(2);
	}
	await expect(pane).toHaveCount(0);
	await settled(page);

	// Reopen from closed: the slot animates back open and the log stays pinned at the bottom.
	const openSamples = sampleVisualMotion(page, axis, {
		untilUnmount: false,
		limitMs: 500,
	});
	await showAgain.click();
	const reopened = await openSamples;
	expect(reopened.sawTransition).toBe(true);
	expect(
		reopened.slotSizes.some(
			(size) => size > 1 && openSlot !== null && size < openSlot[axis] - 1,
		),
	).toBe(true);
	await settled(page);
	const gapAfterReopen = await page.evaluate(() => {
		const el = document.querySelector(".chat-log");
		return el ? el.scrollHeight - el.scrollTop - el.clientHeight : -1;
	});
	expect(gapAfterReopen).toBeGreaterThanOrEqual(0);
	expect(gapAfterReopen).toBeLessThan(48);

	// Reopen mid exit: cancels unmount cleanly and stays open.
	await close.click();
	await expect(pane).toHaveAttribute("data-closing", "true");
	await showAgain.click();
	await expect(pane).not.toHaveAttribute("data-closing");
	await settled(page);
	await expect(pane).toHaveCount(1);
	const afterCancel = await slot.boundingBox();
	expect(
		Math.abs((afterCancel?.[axis] ?? 0) - (openSlot?.[axis] ?? 0)),
	).toBeLessThan(2);

	// Reduced motion: closing unmounts immediately with no exit delay.
	await page.emulateMedia({ reducedMotion: "reduce" });
	await close.click();
	await expect(pane).toHaveCount(0);
	const reducedSlot = await slot.boundingBox();
	expect(reducedSlot?.[axis] ?? -1).toBe(0);
});

test("a visual is drawn even when the app is slow to settle", async ({
	page,
}) => {
	// React runs its scheduled work (and a passive effect with it) through setImmediate when the
	// page has one. A busy app runs that work late; delaying it here lets the visual's frame load
	// and say it is ready first, every run, as it did now and then in CI. The frame must still
	// get its scene.
	await page.addInitScript(() => {
		if (globalThis.window === globalThis.top) {
			Object.assign(globalThis, {
				setImmediate: (run: () => void) => setTimeout(run, 500),
			});
		}
	});
	await openScene(page, "visual");
	await say(page, "Show me where averages land.");
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("they cluster near 3.5")).toBeVisible();
});

test(
	"the learner moves a visual by dragging the picture itself",
	filmed,
	async ({ page }) => {
		await openScene(page, "handle");
		await say(page, "Show me.");
		await expect(page.getByText("watch the number")).toBeVisible();
		const visual = page.frameLocator("iframe").first();
		const dot = visual.locator('[data-key="dot"]');
		await expect(visual.getByText("x = 2")).toBeVisible();
		// The picture is its own control: no slider sits beside it.
		await expect(visual.locator(".kit-slider")).toHaveCount(0);
		// On the phone the visual slides in; measure the dot once it has arrived.
		await settled(page);
		const from = await dot.boundingBox();
		const track = await visual.locator('[data-key="track"]').boundingBox();
		if (!(from && track)) {
			throw new Error("The dot and its track should be drawn.");
		}
		await page.mouse.move(from.x + from.width / 2, from.y + from.height / 2);
		// A quick drag in the visual's sandboxed frame, which the film's timeline cannot hear: its
		// steps land between frames differently each run, so only where it ends is compared.
		const dragged = moving(page, "the learner drags the dot");
		await page.mouse.down();
		await page.mouse.move(
			track.x + track.width * 0.8,
			from.y + from.height / 2,
			{
				steps: 8,
			},
		);
		await page.mouse.up();
		await expect(visual.getByText("x = 8")).toBeVisible();
		dragged();
		await dot.focus();
		await page.keyboard.press("ArrowLeft");
		await expect(visual.getByText("x = 7")).toBeVisible();
		// Also gives the film time to catch up with the drag before the test ends.
		await still(page, "visual-moved.png");
	},
);

/** The map the lesson opens with, flying to today's idea. */
const lessonOpening = /Your map, zooming in/;

test(
	"when the tutor starts a lesson, the learner is taken into it",
	filmed,
	async ({ page }) => {
		await openScene(page, "lesson");
		// The lesson opens with a short flight over the map (under five seconds); the still is after it.
		const opening = page.getByRole("img", { name: lessonOpening });
		await expect(opening).toBeVisible();
		await expect(opening).toBeHidden({ timeout: 10_000 });
		await expect(page.getByText("what number would you expect")).toBeVisible();
		await expect(page.getByRole("banner")).toContainText("Where averages land");
		await still(page, "lesson.png");
	},
);

test("the tutor opens the writing pad with a starting line", async ({
	page,
}) => {
	await openScene(page, "pad");
	await say(page, "Give me one to solve.");
	await expect(page.getByText("Write each step on its own line")).toBeVisible();
	await expect(page.getByText("Solve for x").first()).toBeVisible();
	await expect(page.getByText("Opening the pad")).toBeHidden({
		timeout: 15_000,
	});
	await still(page, "pad.png");
});

/**
 * Shows the map without its glides. The map measures its ideas whenever its layout turns, and a
 * turn mid glide measures at an in between zoom whose rounding moves the final view by a
 * hundredth of a pixel, differently every run. With reduced motion the camera jumps straight to
 * each view, so every measurement happens at the zoom the still shows.
 */
async function withoutGlides(page: Page): Promise<void> {
	await page.emulateMedia({ reducedMotion: "reduce" });
}

test("a returning learner is shown the map of what they know", async ({
	page,
}) => {
	await withoutGlides(page);
	await openScene(page, "map");
	await expect(page.getByText("the rest you have")).toBeVisible();
	await expect(page.getByText("Where you stand").first()).toBeVisible();
	await still(page, "map.png");
});

type Point = readonly [number, number];

interface Box {
	readonly x: number;
	readonly y: number;
	readonly width: number;
	readonly height: number;
}

/** Where the pad's drawing area and the map sit in the Mac's window, which the strokes below were drawn for. */
const macPad: Box = { x: 594, y: 137, width: 652, height: 530.5 };
const macMap: Box = { x: 624, y: 99, width: 643, height: 664 };

/**
 * The strokes are drawn for the Mac's window; on the phone the same area is smaller and lower,
 * so each point moves to the same place within it.
 */
async function placed(
	layout: Layout,
	area: Locator,
	mac: Box,
	points: readonly Point[],
): Promise<Point[]> {
	const box = await area.boundingBox();
	if (layout === "mac" || !box) {
		return [...points];
	}
	return points.map(([x, y]) => [
		Math.round(box.x + ((x - mac.x) / mac.width) * box.width),
		Math.round(box.y + ((y - mac.y) / mac.height) * box.height),
	]);
}

/** Draws one continuous stroke through `points` with the mouse, never resting long enough to snap. */
async function stroke(
	page: Page,
	points: readonly (readonly [number, number])[],
): Promise<void> {
	const [first, ...rest] = points;
	if (!first) {
		return;
	}
	await page.mouse.move(first[0], first[1]);
	await page.mouse.down();
	for (const [x, y] of rest) {
		// biome-ignore lint/performance/noAwaitInLoops: a stroke is a sequence; each move must land before the next
		await page.mouse.move(x, y, { steps: 8 });
	}
	await page.mouse.up();
}

test(
	"on the pad the learner writes, marks, erases a stroke and undoes",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "pad");
		await say(page, "Give me one to solve.");
		await expect(page.getByText("Opening the pad")).toBeHidden({
			timeout: 15_000,
		});
		await page.getByRole("tab", { name: "Write" }).click();
		const tools = page.getByRole("toolbar", { name: "Writing tools" });
		await expect(tools).toBeVisible();

		const pad = page.locator(".ink");
		const onPad = (points: readonly Point[]) =>
			placed(layout, pad, macPad, points);
		const wave = [
			[700, 300],
			[760, 260],
			[820, 320],
			[880, 260],
			[940, 320],
			[1000, 280],
		] as const;
		await stroke(page, await onPad(wave));
		await tools.getByRole("button", { name: "Marker" }).click();
		await stroke(
			page,
			await onPad([
				[700, 420],
				[1000, 420],
			]),
		);
		await still(page, "pad-ink.png");

		await tools.getByRole("button", { name: "Eraser" }).click();
		await stroke(
			page,
			await onPad([
				[850, 230],
				[850, 350],
			]),
		);
		await still(page, "pad-erased.png");

		// Undo brings the stroke back, so the pad is the pad-ink still again; the film shows it.
		await page.getByRole("button", { name: "Undo" }).click();
		await expect(page.getByRole("button", { name: "Redo" })).toBeEnabled();
	},
);

test(
	"the learner zooms and drags the map",
	filmed,
	async ({ page, layout }) => {
		await withoutGlides(page);
		await openScene(page, "map");
		await expect(page.getByText("the rest you have")).toBeVisible();
		await settled(page);
		await page.getByRole("button", { name: "Zoom in" }).click();
		await restPointer(page, layout);
		await still(page, "map-zoomed.png");
		await stroke(
			page,
			await placed(layout, page.locator(".map-view"), macMap, [
				[900, 600],
				[760, 520],
			]),
		);
		await still(page, "map-dragged.png");
		await page.getByRole("button", { name: "Show the whole map" }).click();
		await restPointer(page, layout);
		await still(page, "map-whole.png");
	},
);

test("the tutor opens a code workspace beside the chat", async ({ page }) => {
	await openScene(page, "workspace");
	await say(page, "Can I practise in code?");
	await expect(page.getByText("Run it whenever you like")).toBeVisible();
	await expect(page.getByText("Average of a list").first()).toBeVisible();
	await expect(page.getByText("def mean(xs):")).toBeVisible();
	await still(page, "workspace.png");
});

test(
	"when the tutor finishes a lesson, the map lights up what the learner learned",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "lessonDone");
		await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
			timeout: 10_000,
		});
		await expect(page.getByText("what number would you expect")).toBeVisible();
		await say(page, "About 3.5.");
		// The moment lights each idea in turn, pulls out and settles; only then can the learner go back.
		const back = page.getByRole("button", { name: "Back to chat" });
		await expect(back).toBeEnabled({ timeout: 10_000 });
		await expect(page.getByText("2 more ideas are yours")).toBeVisible();
		await still(page, "lesson-done.png");

		await back.click();
		await expect(
			page.getByText("That was the step your exam leans on"),
		).toBeVisible();
		await restPointer(page, layout);
		await still(page, "lesson-after.png");
	},
);

test("a learner well into a course is shown every idea the tutor picks on a wide map", async ({
	page,
}) => {
	await withoutGlides(page);
	await openScene(page, "wideMap");
	await expect(page.getByText("Estimation is the next stretch")).toBeVisible();
	await expect(page.getByText("Everything so far").first()).toBeVisible();
	await still(page, "map-wide.png");
});
