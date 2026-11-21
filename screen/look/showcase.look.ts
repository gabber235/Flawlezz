/**
 * The showcase: the pictures and films the README shows a newcomer, made to be looked at rather
 * than to pin down one state. Each is a still like any other, so a change to what the README
 * shows is reviewed on its pull request. The README embeds them from the Fearlezz proof host,
 * which serves each picture and film of the newest proven push to main.
 */
import { expect, type Page } from "@playwright/test";
import { openScene, restPointer, settled, still, test } from "./stage.ts";

/** The line under the chat once the tutor has read the learner's notes. */
const readLine = /^Read week-3-estimation\.md: \d+ ideas/;

const notes = [
	"# Week 3: estimation",
	"",
	"The standard error is the spread of an estimate across samples. The sampling distribution is what you would see if you repeated the study many times. The central limit theorem says averages bunch up into a bell shape.",
	"",
	"# Week 4: intervals",
	"",
	"A confidence interval is an estimate plus or minus a margin of error, which is a few standard errors wide.",
].join("\n");

/**
 * Drags the explorable's slider one step at a time, slowly enough that the film shows the bars
 * gathering into a bell rather than jumping there.
 */
async function dragDice(page: Page, to: number): Promise<void> {
	const slider = page.frameLocator("iframe").first().locator(".kit-slider");
	await slider.focus();
	for (let n = 1; n < to; n++) {
		// biome-ignore lint/performance/noAwaitInLoops: each step must land before the next, as a learner drags
		await slider.press("ArrowRight");
		await page.waitForTimeout(350);
	}
	// A learner who let go shows no focus ring.
	await slider.blur();
}

test("the tutor answers with a picture the learner can play with", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseHero");
	// Typed as a learner types, so the film shows the question being asked.
	const box = page.getByRole("textbox", { name: "Message to the tutor" });
	await box.pressSequentially("Why do averages always end up bell shaped?", {
		delay: 45,
	});
	await box.press("Enter");
	await expect(
		page.getByText("When does it start to look like a bell"),
	).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("every face as likely")).toBeVisible();
	await settled(page);
	// A moment to read the answer before the learner reaches for the slider.
	await page.waitForTimeout(1200);
	await dragDice(page, 10);
	await expect(visual.getByText("10 dice")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "showcase-hero.png");
});

test("the tutor reads the learner's notes and finds out what they know", async ({
	page,
	layout,
}) => {
	await openScene(page, "showcaseProbe");
	const choosing = page.waitForEvent("filechooser");
	await page.getByRole("button", { name: "Add material" }).click();
	await (await choosing).setFiles({
		name: "week-3-estimation.md",
		mimeType: "text/markdown",
		buffer: Buffer.from(notes),
	});
	const first = page.locator(".ask").first();
	await expect(first.getByText("By what factor")).toBeVisible();
	await expect(page.getByText(readLine)).toBeVisible({ timeout: 10_000 });
	await first
		.getByLabel("Your answer")
		.pressSequentially("0.5", { delay: 120 });
	await first.getByRole("button", { name: "Lock in" }).click();
	await expect(page.getByText("Why does averaging more samples")).toBeVisible();
	await expect(first.getByText("Spot on")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "showcase-probe.png");
});

test("the learner sees the whole map of what they know", async ({
	page,
	layout,
}) => {
	// The map's glides land a hundredth of a pixel apart from run to run (study.look.ts), so the
	// camera jumps straight to each view.
	await page.emulateMedia({ reducedMotion: "reduce" });
	await openScene(page, "showcaseMap");
	await expect(page.getByText("is the next stretch")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "showcase-map.png");
});
