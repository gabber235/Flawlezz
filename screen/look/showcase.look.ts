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
import { expect, type Page } from "@playwright/test";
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
	await openScene(page, "showcaseWork");
	await ask(page, "Why is summer warmer? The sun isn't much closer.");
	await expect(page.getByText("so each patch warms less")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	await ask(page, "I don't quite get it. Can you show me?");
	await expect(page.getByText("as the sun climbs toward summer")).toBeVisible();
	const visual = page.frameLocator("iframe").first();
	await expect(visual.getByText("Sun at 15°")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	await drag(page, 9);
	await expect(visual.getByText("Sun at 60°")).toBeVisible();
	await ask(page, "Oh, that helps. I like it when you show me first.");
	await expect(page.getByText("I'll suggest starting with one")).toBeVisible();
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
