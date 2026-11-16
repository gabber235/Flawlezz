import { expect, type Page } from "@playwright/test";
import type { SceneName } from "../../engine/src/stage/scenes.ts";

/** What the stage answers for a scene: the engine to open, and the moment the scene happens. */
interface Staged {
	readonly url: string;
	readonly token: string;
	readonly time: number;
}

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

/**
 * Opens the screen on a fresh engine set up as `scene` (engine/src/stage/scenes.ts), with the
 * browser's clock fixed to the scene's moment, so nothing on screen depends on when the test ran.
 */
export async function openScene(page: Page, scene: SceneName): Promise<void> {
	const response = await page.request.post(`/stage/${scene}`);
	expect(response.ok(), `the stage knows the scene ${scene}`).toBe(true);
	const { url, token, time } = staged(await response.json());
	await page.clock.setFixedTime(time);
	const query = new URLSearchParams({ engine: url, token });
	await page.goto(`/?${query}`);
}

/** Types a message to the tutor and sends it, as the learner does. */
export async function say(page: Page, text: string): Promise<void> {
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	await box.fill(text);
	await box.press("Enter");
}
