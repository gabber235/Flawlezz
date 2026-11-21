/**
 * The showcase: the films and pictures the README shows a newcomer, made to be looked at rather
 * than to pin down one state. Each test is one thing Flawlezz does, in a subject of its own
 * (engine/src/stage/showcase.ts), filmed like every look test and stilled at its best moment, so
 * a change to what the README shows is reviewed on its pull request. The README embeds them from
 * the Fearlezz proof host, which serves those of the newest proven push to main.
 *
 * The films are what the README leads with, so the learner here types and drags at a pace a
 * viewer can follow, and the tests wait a moment where a viewer would want to read.
 */
import { expect, type Locator, type Page } from "@playwright/test";
import {
	type Layout,
	onlyOn,
	openScene,
	restPointer,
	settled,
	still,
	test,
} from "./stage.ts";

/** The line under the chat once the tutor has read the learner's notes. */
const readNotes = /^Read cell-respiration\.md/;
/** The map's opening flight, which a lesson starts with. */
const lessonOpening = /Your map, zooming in/;
/** The Phone section's button in the settings, which reads its name and then its state. */
const phoneSection = /^Phone/;

/** How long a viewer of the film gets to read what just landed. */
const readingPause = 1200;
/** Milliseconds between keys, as a learner types. */
const typingDelay = 45;
/** Milliseconds between steps of a slider, so the film shows the picture change as it moves. */
const dragStep = 350;
/** How far the camera zooms in at most, so the film stays sharp. */
const closest = 1.8;
/** Room the camera leaves around what it shows, in page pixels. */
const cameraRoom = 24;
/** How long the camera takes to move, in milliseconds. */
const cameraMove = 600;
/** How long the film takes to fade in once the curtain opens, in milliseconds. */
const curtainFade = 500;

// The showcase plays at a viewer's pace, with pauses to read, so a film takes longer than a look
// test's usual 30 seconds.
test.describe.configure({ timeout: 60_000 });

/** Types a message to the tutor at a learner's pace and sends it. */
async function ask(page: Page, text: string): Promise<void> {
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	await box.pressSequentially(text, { delay: typingDelay });
	await box.press("Enter");
}

/** Answers the question card at `index` at a learner's pace and locks it in. */
async function answerCard(
	page: Page,
	index: number,
	text: string,
): Promise<void> {
	const card = page.locator(".ask").nth(index);
	await card.getByLabel("Your answer").pressSequentially(text, {
		delay: typingDelay * 2,
	});
	await card.getByRole("button", { name: "Lock in" }).click();
}

/** Drags the open visual's slider `steps` steps to the right, one at a time, then lets go. */
async function drag(page: Page, steps: number): Promise<void> {
	const slider = page.frameLocator("iframe").first().locator(".kit-slider");
	await slider.focus();
	for (let step = 0; step < steps; step++) {
		// biome-ignore lint/performance/noAwaitInLoops: each step must land before the next, as a learner drags
		await slider.press("ArrowRight");
		await page.waitForTimeout(dragStep);
	}
	// A learner who let go shows no focus ring.
	await slider.blur();
}

/** Says `text` through the stand in shell, as the recognizer hears the learner so far. */
async function hear(page: Page, text: string): Promise<void> {
	await page.evaluate(
		(words) => globalThis.lookShell.emit("voice-heard", { text: words }),
		text,
	);
}

/**
 * Keeps the film blank from the first frame until `openCurtain`, so it can open on a conversation
 * already going instead of the welcome. Fearlezz cuts blank frames from a film's start. Call it
 * before the scene opens; only the top page hides, not the visuals' frames.
 */
async function closeCurtain(page: Page): Promise<void> {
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
async function dropCurtain(page: Page): Promise<void> {
	await page.evaluate((fade) => {
		const curtain = document.getElementById("film-curtain");
		if (curtain) {
			curtain.textContent = `body > * { opacity: 0 !important; transition: opacity ${fade}ms ease-in; }`;
		}
	}, curtainFade);
	await page.waitForTimeout(curtainFade);
}

/** Fades the film in on what the page shows now. */
async function openCurtain(page: Page): Promise<void> {
	await page.evaluate((fade) => {
		const curtain = document.getElementById("film-curtain");
		if (curtain) {
			curtain.textContent = `body > * { opacity: 1; transition: opacity ${fade}ms ease-out; }`;
		}
	}, curtainFade);
	await page.waitForTimeout(curtainFade);
}

/** A box on the page, as Playwright measures one. */
interface Box {
	x: number;
	y: number;
	width: number;
	height: number;
}

/**
 * Where the open visual's picture is drawn on the page: its svg fills the pane, and the drawing
 * keeps its own proportions in the middle of it.
 */
async function drawing(page: Page): Promise<Box> {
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
async function camera(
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
			const unzoom = (x: number, y: number) => [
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
async function point(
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
				hand.innerHTML =
					'<svg width="34" height="34" viewBox="0 0 24 24"><path d="M4 2 L4 19 L8.6 14.8 L11.7 21.4 L14.6 20.1 L11.6 13.6 L18 13.6 Z" fill="#111" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/></svg>';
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
async function reachSlider(page: Page): Promise<void> {
	const { range, at } = await sliderTrack(page);
	const handle = at(range.value);
	await point(page, handle.x, handle.y, reach);
}

/** Drags the open visual's slider handle with the pointer to `value`, as a learner's hand would. */
async function dragSlider(page: Page, value: number): Promise<void> {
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

/** Ends a film on a still moment, without a hover highlight caught halfway. */
async function finish(page: Page, layout: Layout, name: string): Promise<void> {
	await restPointer(page, layout);
	await still(page, name);
	await page.waitForTimeout(readingPause);
}

test("the tutor answers with a picture the learner can play with", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseHero");
	await ask(page, "Why do averages always end up bell shaped?");
	await expect(
		page.getByText("When does it start to look like a bell"),
	).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("every face as likely")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	await drag(page, 9);
	await expect(visual.getByText("10 dice")).toBeVisible();
	await finish(page, layout, "showcase-hero.png");
});

test("biology: the tutor reads the learner's notes and finds out what they know", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseNotes");
	const choosing = page.waitForEvent("filechooser");
	await page.getByRole("button", { name: "Add material" }).click();
	await (await choosing).setFiles({
		name: "cell-respiration.md",
		mimeType: "text/markdown",
		buffer: Buffer.from(
			[
				"# Cell respiration",
				"",
				"Glycolysis splits glucose into pyruvate in the cytoplasm. The Krebs cycle runs in the mitochondria. The electron transport chain needs oxygen as the final electron acceptor.",
				"",
				"# Yield",
				"",
				"One glucose gives about 30 ATP with oxygen, and 2 by fermentation without it.",
			].join("\n"),
		),
	});
	await expect(page.getByText("Where in the cell")).toBeVisible();
	await expect(page.getByText(readNotes)).toBeVisible({
		timeout: 10_000,
	});
	await page.waitForTimeout(readingPause);
	await answerCard(page, 0, "In the cytoplasm");
	await expect(page.getByText("need oxygen at the very end")).toBeVisible();
	await expect(page.locator(".ask").first().getByText("Spot on")).toBeVisible();
	await finish(page, layout, "showcase-notes.png");
});

test("physics: the learner turns the launch angle to find the furthest throw", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseExplore");
	await ask(page, "What angle throws a ball the furthest?");
	await expect(page.getByText("Which angle wins")).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("15°: it lands")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	await drag(page, 6);
	await expect(visual.getByText("45°: the furthest")).toBeVisible();
	await finish(page, layout, "showcase-explore.png");
});

test("maths: the learner works an equation on the pad, a line at a time", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcasePad");
	await ask(page, "Can we practise solving equations?");
	await expect(page.getByText("Opening the pad")).toBeHidden({
		timeout: 15_000,
	});
	await expect(page.getByText("I'll look when you're done")).toBeVisible();
	const lines = page.locator("math-field");
	for (const [index, line] of ["3x=15", "x=5"].entries()) {
		// biome-ignore lint/performance/noAwaitInLoops: the learner writes one line after the other
		await page.getByRole("button", { name: "New line" }).click();
		await expect(lines).toHaveCount(index + 2);
		await lines.last().click();
		await page.keyboard.type(line, { delay: typingDelay * 3 });
	}
	// The math field draws its own caret, which blinks; a learner who looks up leaves the line.
	await lines.last().evaluate((field) => (field as HTMLElement).blur());
	await expect(page.locator("math-field")).toHaveCount(3);
	await finish(page, layout, "showcase-pad.png");
});

test("programming: the learner finishes a function, runs it, and the check passes", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseCode");
	await ask(page, "Let me try writing it myself.");
	await expect(page.getByText("Run it whenever you like")).toBeVisible();
	await page.getByText("pass", { exact: true }).dblclick();
	await page.keyboard.type("return sum(len(w) for w in words) / len(words)", {
		delay: typingDelay,
	});
	await page.getByRole("button", { name: "Run" }).click();
	await expect(page.getByText("3.0").first()).toBeVisible();
	await page.waitForTimeout(readingPause);
	await page.getByRole("button", { name: "Check" }).click();
	await expect(
		page.getByText("what should it do with an empty list"),
	).toBeVisible();
	await finish(page, layout, "showcase-code.png");
});

test("history: the tutor reads a page and quotes it word for word", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseSources");
	await ask(page, "Why did printing spread so fast after Gutenberg?");
	await expect(page.getByText("Why would cheap type matter")).toBeVisible();
	await expect(page.getByText("metal movable type").first()).toBeVisible();
	await finish(page, layout, "showcase-sources.png");
});

test("chemistry: the learner answers out loud, the sum is worked out, and locks it in by voice", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone has no voice yet");
	await openScene(page, "showcaseVoice");
	await ask(page, "Let's do stoichiometry.");
	await expect(page.getByText("How many moles of water")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await page.getByRole("button", { name: "Talk" }).first().click();
	const said = [
		"So thirty six grams",
		"So thirty six grams divided by eighteen grams per mole",
		"So thirty six grams divided by eighteen grams per mole, so that's two",
	];
	for (const words of said) {
		// biome-ignore lint/performance/noAwaitInLoops: the words arrive as the learner says them
		await hear(page, words);
		await page.waitForTimeout(dragStep * 2);
	}
	await expect(page.getByText("moles of water").last()).toBeVisible();
	await restPointer(page, layout);
	await still(page, "showcase-voice.png");
	await hear(page, `${said.at(-1)}. Lock it in.`);
	await expect(page.getByText("Two moles, exactly")).toBeVisible();
	await finish(page, layout, "showcase-voice-locked.png");
});

test("economics: a wrong answer gets a question back, and the tutor asks before changing how it teaches", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseThink");
	await ask(page, "Teach me how prices work.");
	await expect(page.getByText("Does its revenue double")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await answerCard(page, 0, "Yes");
	await expect(page.getByText("what do you think happens")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await ask(page, "Fewer people buy it, so revenue might not double");
	await expect(page.getByText("Should I teach you that way")).toBeVisible();
	await finish(page, layout, "showcase-think.png");
});

test("astronomy: the learner says what they don't get, and the tutor shows it another way", async ({
	page,
	layout,
}) => {
	await closeCurtain(page);
	await openScene(page, "showcaseWork");
	const composer = page.locator(".composer");
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	const lastSaid = () => page.locator(".bubble-learner").last();
	const lastReply = () => page.locator(".tutor-message").last();
	// The film opens on a conversation already going: the first question went out before it.
	await box.fill("Can we do some astronomy today?");
	await box.press("Enter");
	await expect(
		page.getByText("What have you been wondering about"),
	).toBeVisible();
	await box.fill("How far away is the sun, actually?");
	await box.press("Enter");
	await expect(page.getByText("eight minutes to reach you")).toBeVisible();
	await box.fill("So why is summer warmer?");
	await box.press("Enter");
	await expect(page.getByText("what's your best guess")).toBeVisible();
	await box.fill("Isn't the sun closer in summer?");
	await box.press("Enter");
	await expect(page.getByText("Longer days add to it")).toBeVisible();
	await settled(page);
	await camera(page, lastSaid(), lastReply(), composer);
	await openCurtain(page);
	await page.waitForTimeout(readingPause);
	await box.pressSequentially("I don't quite get it. Can you show me?", {
		delay: typingDelay,
	});
	// Anticipation: the camera steps back before it goes, so the visual is seen arriving.
	await camera(page);
	await box.press("Enter");
	await expect(page.getByText("as the sun climbs toward summer")).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("Sun at 15°")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	// The control first, and the hand reaching for it; then the picture it moves joins the frame.
	const control = visual.locator(".kit-param");
	await camera(page, control);
	await reachSlider(page);
	await camera(page, await drawing(page), control);
	await page.waitForTimeout(readingPause / 2);
	await dragSlider(page, 60);
	await expect(visual.getByText("Sun at 60°")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await camera(page, lastReply(), composer);
	await ask(page, "That helps. I like it when you show me first.");
	await expect(page.getByText("I'll suggest starting with one")).toBeVisible();
	await camera(page, lastSaid(), lastReply());
	await page.waitForTimeout(readingPause);
	// Days later, in a new chat, the tutor proposes teaching that way.
	await dropCurtain(page);
	await openScene(page, "showcaseWorkLater");
	const proposal = page.locator(".teaching-card");
	await expect(proposal).toBeVisible();
	await settled(page);
	await camera(page, proposal);
	await openCurtain(page);
	await page.waitForTimeout(readingPause);
	await proposal.getByRole("button", { name: "Yes, do that" }).click();
	await expect(page.getByText("Pictures first from now on")).toBeVisible();
	await camera(page, page.locator(".teaching-settled").first(), lastReply());
	await finish(page, layout, "showcase-work.png");
});

test("networking: a lesson on a paper ends, and the map lights up what the learner learned", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseLesson");
	await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
		timeout: 10_000,
	});
	await expect(page.getByText("no ground station below it")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await ask(
		page,
		"It could pass it to the next satellite until one is over land",
	);
	const back = page.getByRole("button", { name: "Back to chat" });
	await expect(back).toBeEnabled({ timeout: 10_000 });
	await expect(page.getByText("2 more ideas are yours")).toBeVisible();
	await finish(page, layout, "showcase-lesson.png");
});

test("languages, on the phone: a quick question on the go", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "phone", "this one shows learning away from the Mac");
	await openScene(page, "showcasePhone");
	await ask(page, "Quiz me on Spanish verbs");
	await expect(page.getByText("we eat")).toBeVisible();
	await page.waitForTimeout(readingPause);
	await answerCard(page, 0, "comemos");
	await expect(page.getByText("Same pattern")).toBeVisible();
	await finish(page, layout, "showcase-phone.png");
});

test("models: the learner picks which model teaches them", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the Mac connects the models");
	await openScene(page, "showcaseModels");
	await page.getByRole("button", { name: "Settings" }).click();
	const settings = page.getByRole("dialog", { name: "Settings" });
	await expect(
		settings.getByRole("heading", { name: "Tutor", level: 2 }),
	).toBeVisible();
	await page.waitForTimeout(readingPause);
	await settings.getByRole("button", { name: "Change" }).first().click();
	await expect(settings.getByText("Gemini 2.5 Pro")).toBeVisible();
	await finish(page, layout, "showcase-models.png");
});

test("phone setup: the Mac shows a code, and the phone scans it", async ({
	page,
	layout,
}) => {
	if (layout === "phone") {
		await openScene(page, "showcasePhone", { link: "unpaired" });
		await expect(page.getByText("Pair with your Mac")).toBeVisible();
		await finish(page, layout, "showcase-pair.png");
		return;
	}
	await openScene(page, "showcaseModels");
	await page.getByRole("button", { name: "Settings" }).click();
	await page
		.getByRole("navigation", { name: "Sections" })
		.getByRole("button", { name: phoneSection })
		.click();
	await page.waitForTimeout(readingPause);
	await page.getByRole("button", { name: "Pair a phone" }).click();
	await expect(
		page.getByRole("img", { name: "Pairing code to scan with your phone" }),
	).toBeVisible();
	await finish(page, layout, "showcase-pair.png");
});
