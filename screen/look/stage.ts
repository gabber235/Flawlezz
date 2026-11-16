import { expect, type Page } from "@playwright/test";

/** Every look happens at the same moment, matching the stage engine's clock. */
const sceneTime = new Date(Date.UTC(2026, 10, 16, 9, 30));

/**
 * Opens the screen on a fresh engine set up as `scene` (engine/src/stage/scenes.ts), with the
 * browser's clock fixed so nothing on screen depends on when the test ran.
 */
export async function openScene(page: Page, scene: string): Promise<void> {
	await page.clock.setFixedTime(sceneTime);
	const response = await page.request.post(`/stage/${scene}`);
	expect(response.ok(), `the stage knows the scene ${scene}`).toBe(true);
	const { url, token } = (await response.json()) as {
		url: string;
		token: string;
	};
	const query = new URLSearchParams({ engine: url, token });
	await page.goto(`/?${query}`);
}

/** Types a message to the tutor and sends it, as the learner does. */
export async function say(page: Page, text: string): Promise<void> {
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	await box.fill(text);
	await box.press("Enter");
}
