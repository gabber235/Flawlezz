import { expect, type Page, test } from "@playwright/test";
import { openScene, say } from "./stage.ts";

test("a new learner is asked to connect a model first", async ({ page }) => {
	await openScene(page, "connect");
	await expect(page.getByText("OpenRouter").first()).toBeVisible();
	await expect(page).toHaveScreenshot("connect.png");
});

test("a signed in learner is welcomed by the tutor", async ({ page }) => {
	await openScene(page, "welcome");
	await expect(
		page.getByRole("textbox", { name: "Message to the tutor" }),
	).toBeVisible();
	await expect(page).toHaveScreenshot("welcome.png");
});

test("the tutor's reply shows lists and math", async ({ page }) => {
	await openScene(page, "reply");
	await say(page, "What is a standard error?");
	await expect(page.getByText("four times as many samples")).toBeVisible();
	await expect(page.locator(".katex-display")).toBeVisible();
	await expect(page).toHaveScreenshot("reply.png");
});

test("a visual sits between the tutor's words", async ({ page }) => {
	await openScene(page, "visual");
	await say(page, "Show me where averages land.");
	await expect(page.getByText("Step through it")).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("they cluster near 3.5")).toBeVisible();
	await expect(page).toHaveScreenshot("visual.png");
});

/** The map the lesson opens with, flying to today's idea. */
const lessonOpening = /Your map, zooming in/;

test("when the tutor starts a lesson, the learner is taken into it", async ({
	page,
}) => {
	await openScene(page, "lesson");
	// The lesson opens with a short flight over the map (under five seconds); the still is after it.
	const opening = page.getByRole("img", { name: lessonOpening });
	await expect(opening).toBeVisible();
	await expect(opening).toBeHidden({ timeout: 10_000 });
	await expect(page.getByText("what number would you expect")).toBeVisible();
	await expect(page.getByRole("banner")).toContainText("Where averages land");
	await expect(page).toHaveScreenshot("lesson.png");
});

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
	await expect(page).toHaveScreenshot("pad.png");
});

test("a returning learner is shown the map of what they know", async ({
	page,
}) => {
	await openScene(page, "map");
	await expect(page.getByText("the rest you have")).toBeVisible();
	await expect(page.getByText("Where you stand").first()).toBeVisible();
	await expect(page).toHaveScreenshot("map.png");
});

test("settings open over the chat", async ({ page }) => {
	await openScene(page, "welcome");
	await page.getByRole("button", { name: "Settings" }).click();
	await expect(
		page.getByRole("button", { name: "Close settings" }),
	).toBeVisible();
	await expect(page).toHaveScreenshot("settings.png");
});

/**
 * Moves the pointer off the controls it just pressed, so a still never catches a hover
 * highlight halfway through its fade.
 */
async function restPointer(page: Page): Promise<void> {
	await page.mouse.move(2, 2);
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

test("on the pad the learner writes, marks, erases a stroke and undoes", async ({
	page,
}) => {
	await openScene(page, "pad");
	await say(page, "Give me one to solve.");
	await expect(page.getByText("Opening the pad")).toBeHidden({
		timeout: 15_000,
	});
	await page.getByRole("tab", { name: "Write" }).click();
	const tools = page.getByRole("toolbar", { name: "Writing tools" });
	await expect(tools).toBeVisible();

	const wave = [
		[700, 300],
		[760, 260],
		[820, 320],
		[880, 260],
		[940, 320],
		[1000, 280],
	] as const;
	await stroke(page, wave);
	await tools.getByRole("button", { name: "Marker" }).click();
	await stroke(page, [
		[700, 420],
		[1000, 420],
	]);
	await expect(page).toHaveScreenshot("pad-ink.png");

	await tools.getByRole("button", { name: "Eraser" }).click();
	await stroke(page, [
		[850, 230],
		[850, 350],
	]);
	await expect(page).toHaveScreenshot("pad-erased.png");

	await page.getByRole("button", { name: "Undo" }).click();
	await expect(page).toHaveScreenshot("pad-undone.png");
});

test("the learner zooms and drags the map", async ({ page }) => {
	await openScene(page, "map");
	await expect(page.getByText("the rest you have")).toBeVisible();
	await page.getByRole("button", { name: "Zoom in" }).click();
	await restPointer(page);
	await expect(page).toHaveScreenshot("map-zoomed.png");
	await stroke(page, [
		[900, 600],
		[760, 520],
	]);
	await expect(page).toHaveScreenshot("map-dragged.png");
	await page.getByRole("button", { name: "Show the whole map" }).click();
	await restPointer(page);
	await expect(page).toHaveScreenshot("map-whole.png");
});

test("the tutor opens a code workspace beside the chat", async ({ page }) => {
	await openScene(page, "workspace");
	await say(page, "Can I practise in code?");
	await expect(page.getByText("Run it whenever you like")).toBeVisible();
	await expect(page.getByText("Average of a list").first()).toBeVisible();
	await expect(page.getByText("def mean(xs):")).toBeVisible();
	await expect(page).toHaveScreenshot("workspace.png");
});
