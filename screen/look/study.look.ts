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
