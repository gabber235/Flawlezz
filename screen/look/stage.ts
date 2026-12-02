import { appendFile, mkdir, rename } from "node:fs/promises";
import { dirname } from "node:path";
import process from "node:process";
import {
	test as base,
	expect,
	type Locator,
	type Page,
} from "@playwright/test";
import type { SceneName } from "../../engine/src/stage/scenes.ts";
import { type ShellSetup, standInShell } from "./shell.ts";
import { filming, startTimeline, steady, timelineLines } from "./timeline.ts";

function staged(answer: unknown): Staged {
	if (
		typeof answer === "object" &&
		answer !== null &&
		"url" in answer &&
		"token" in answer &&
		"time" in answer
	) {
		const { url, token, time } = answer;
		if (
			typeof url === "string" &&
			typeof token === "string" &&
			typeof time === "number"
		) {
			return { url, token, time };
		}
	}
	throw new Error(
		`the stage answered something else: ${JSON.stringify(answer)}`,
	);
}

/** Starts a fresh engine set up as `scene` and says where it is, without opening the screen. */
async function stageScene(page: Page, scene: SceneName): Promise<Staged> {
	const response = await page.request.post(`/stage/${scene}`);
	expect(response.ok(), `the stage knows the scene ${scene}`).toBe(true);
	return staged(await response.json());
}

/**
 * Gives every event a steady time: each one read is 16 ms after the one before. The pad works out
 * pen pressure from how fast the pointer moved between events, and the real times depend on how
 * busy the machine is, so the same stroke would come out thicker or thinner from run to run.
 * Runs in the page (Playwright serializes it), so it uses nothing from outside its body.
 */
function steadyEventTimes(): void {
	const stamps = new WeakMap<Event, number>();
	let last = 0;
	Object.defineProperty(Event.prototype, "timeStamp", {
		configurable: true,
		get(this: Event) {
			let stamp = stamps.get(this);
			if (stamp === undefined) {
				last += 16;
				stamp = last;
				stamps.set(this, stamp);
			}
			return stamp;
		},
	});
}

/**
 * Where the films and what happened in them go: Fearlezz's folder for the run, or one beside the
 * tests outside a Fearlezz run. A film is named films/viewport/theme/test, like the stills
 * (playwright.config.ts), so the proof host shows a test's films as variants of one, and a README
 * can name a film by its test. Fearlezz finds films under the run's films folder, and reads what
 * happened in each (timeline.ts) from its proof.jsonl.
 */
const out = process.env.FEARLEZZ_OUT ?? "look/.out";

/** How long a film holds on where its test ended, in milliseconds. */
const filmHold = 1000;

/** A test's title as a file name: "the learner zooms the map" becomes the-learner-zooms-the-map. */
function filmName(title: string): string {
	return title
		.toLowerCase()
		.replace(/[^a-z0-9]+/g, "-")
		.replace(/^-|-$/g, "");
}

/** Which of the screen's layouts a project plays: the Mac's window or the iPhone's. */
export type Layout = "mac" | "phone";

/** The options a project sets for its tests (playwright.config.ts). */
export interface LookOptions {
	readonly layout: Layout;
}

/** What the stage answers for a scene: the engine to open, and the moment the scene happens. */
export interface Staged {
	readonly url: string;
	readonly token: string;
	readonly time: number;
}

/**
 * Marks a test whose film shows something its stills cannot: a flow, a drag, a screen that
 * changes. Only these tests keep their film; a test that loads and holds on one screen would
 * film exactly what its still shows, and a person would review the same screen twice.
 */
export const filmed = { tag: "@film" } as const;

/**
 * The look tests' `test`, which knows the project's layout and films every test marked `filmed`
 * under a name of its own (Playwright's own folder names say nothing of viewport and theme),
 * with what happened in it (timeline.ts).
 *
 * It films with the page's screencast rather than Playwright's `video` option: the screencast
 * hands over each frame as it records it, and the first one's wall clock moment is the film's
 * first frame, which places every mark in the film exactly. Tests that keep no film record none.
 */
export const test = base.extend<LookOptions & { film: undefined }>({
	layout: ["mac", { option: true }],
	film: [
		async ({ page }, use, info) => {
			if (!info.tags.includes(filmed.tag)) {
				await use(undefined);
				return;
			}
			let start: number | undefined;
			const recording = info.outputPath("film.webm");
			await startTimeline(page);
			const size = page.viewportSize();
			await page.screencast.start({
				path: recording,
				...(size ? { size } : {}),
				onFrame: ({ timestamp }) => {
					start ??= timestamp;
				},
			});
			await use(undefined);
			// The recorder writes a frame only after the screen changed, and stopping drops the frames it
			// has not written yet: a test that ends as its last change lands would leave that change out
			// of its film. The film holds on where it ended, so a viewer sees it.
			await page.waitForTimeout(filmHold);
			await page.screencast.stop();
			// A test skipped on this layout has filmed only a blank page before it skipped.
			if (info.status === "skipped" || start === undefined) {
				return;
			}
			const [viewport, theme] = info.project.name.split("-");
			const film = `films/${viewport}/${theme}/${filmName(info.title)}.webm`;
			await mkdir(dirname(`${out}/${film}`), { recursive: true });
			await rename(recording, `${out}/${film}`);
			const lines = timelineLines(page, film, start);
			await appendFile(
				`${out}/proof.jsonl`,
				lines.map((line) => `${JSON.stringify(line)}\n`).join(""),
			);
		},
		// Stopping the screencast waits for the film's encoder to catch up, which takes 15 to 25 seconds
		// after a long test on an idle machine. It gets its own time so it does not run out the
		// test's timeout.
		{ auto: true, timeout: 60_000 },
	],
});

/** Skips the running test on the other layout, for a picture only `wanted` has, saying why. */
export function onlyOn(layout: Layout, wanted: Layout, reason: string): void {
	// biome-ignore lint/suspicious/noSkippedTests: a picture only one layout has is skipped on the other, with the reason in the report
	test.skip(layout !== wanted, reason);
}

/** Opens the screen on the engine of a scene already staged, as a second window would. */
export async function showScene(
	page: Page,
	{ url, token, time }: Staged,
	shell: Partial<Pick<ShellSetup, "link">> = {},
): Promise<void> {
	await page.clock.setFixedTime(time);
	await page.addInitScript(steadyEventTimes);
	await page.addInitScript(standInShell, {
		engine: { url, token },
		voice: true,
		link: shell.link ?? "connected",
	});
	const query = new URLSearchParams({ engine: url, token });
	await page.goto(`/?${query}`);
	// A film opens on a stretch Fearlezz does not time, the scene loading and fading in, which
	// takes a little longer or shorter each run; the test goes on once it holds still, so that
	// stretch ends before the learner first acts (timeline.ts).
	if (filming(page)) {
		await settled(page);
	}
}

/**
 * Opens the screen on a fresh engine set up as `scene` (engine/src/stage/scenes.ts), inside a
 * stand in for the app's shell (shell.ts), with the browser's clock fixed to the scene's
 * moment, so nothing on screen depends on when the test ran. The iPhone's user agent makes the
 * screen take its phone layout, which reaches the engine over the stand in's link to the Mac.
 */
export async function openScene(
	page: Page,
	scene: SceneName,
	shell: Partial<Pick<ShellSetup, "link">> = {},
): Promise<Staged> {
	const playing = await stageScene(page, scene);
	await showScene(page, playing, shell);
	return playing;
}

/** Stops the scene's engine, as when it crashes or the Mac sleeps; the screen keeps what it has. */
export async function stopEngine(page: Page): Promise<void> {
	const response = await page.request.post("/stage-engine/stop");
	expect(response.ok(), "the stage stopped its engine").toBe(true);
}

/** Starts the stopped engine again on the same address, so the screen finds it by itself. */
export async function restartEngine(page: Page): Promise<void> {
	const response = await page.request.post("/stage-engine/start");
	expect(response.ok(), "the stage started its engine again").toBe(true);
}

/** Types a message to the tutor and sends it, as the learner does. */
export async function say(page: Page, text: string): Promise<void> {
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	await box.fill(text);
	await box.press("Enter");
}

/**
 * Waits until nothing on screen moves: every finite animation has ended (endless ones, such as the
 * typing dots, never do) and the page's markup stayed the same for a moment, which also covers
 * what moves from script, such as the map gliding to a new view. A map control pressed while the
 * map still glides starts from wherever the glide was, which differs from run to run.
 */
export async function settled(page: Page): Promise<void> {
	await page.waitForFunction(() =>
		document
			.getAnimations()
			.every(
				(animation) =>
					animation.playState !== "running" ||
					animation.effect?.getTiming().iterations === Number.POSITIVE_INFINITY,
			),
	);
	let before = "";
	await expect
		.poll(
			async () => {
				const now = await page.evaluate(() => document.body.innerHTML);
				const same = now === before;
				before = now;
				return same;
			},
			{ intervals: [250], timeout: 15_000 },
		)
		.toBe(true);
	steady(page);
}

/**
 * Takes a still once nothing on screen moves. Panels slide in with springs and the chat follows
 * them; a screenshot taken during the slow end of a spring can match the frame after it and land
 * a pixel off from run to run. `of` stills only that part of the page, when the rest would repeat
 * another still.
 */
export async function still(
	page: Page,
	name: string,
	of?: Locator,
): Promise<void> {
	await settled(page);
	await expect(of ?? page).toHaveScreenshot(name);
}

/**
 * Moves the pointer off the controls it just pressed, so a still never catches a hover
 * highlight halfway through its fade. A touch screen has no pointer to move.
 */
export async function restPointer(page: Page, layout: Layout): Promise<void> {
	if (layout === "mac") {
		await page.mouse.move(2, 2);
	}
}
