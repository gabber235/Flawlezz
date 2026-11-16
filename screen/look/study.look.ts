import { expect, test } from "@playwright/test";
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

test("when the tutor starts a lesson, the learner is taken into it", async ({
	page,
}) => {
	await openScene(page, "lesson");
	await say(page, "Can we do a lesson?");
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
