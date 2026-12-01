/**
 * The showcase: the films the README shows a newcomer, made to be looked at rather than to pin
 * down one state. Each test is one thing Flawlezz does, in a subject of its own
 * (engine/src/stage/showcase.ts), filmed so a change to what the README shows is reviewed on its
 * pull request. The README embeds them from the Fearlezz proof host, which serves those of the
 * newest proven push to main. They take no stills: a still would repeat the film's last frame,
 * and the look tests already still every screen. Only the films the README shows are recorded,
 * so most play on the Mac alone.
 *
 * The films are what the README leads with, so the learner here types and drags at a pace a
 * viewer can follow, and the tests wait a moment where a viewer would want to read.
 */
import { expect, type Page } from "@playwright/test";
import {
	camera,
	cameraOnBody,
	closeCurtain,
	type DrawingPoint,
	dragHandle,
	dragSlider,
	drawing,
	dropCurtain,
	openCurtain,
	press,
	reachHandle,
	reachSlider,
} from "./film.ts";
import {
	filmed,
	type Layout,
	onlyOn,
	openScene,
	restPointer,
	settled,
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
/** How long a viewer gets to read a card with a few lines on it, such as a proposed teaching change. */
const proposalPause = 3500;
/** Milliseconds between keys, as a learner types. */
const typingDelay = 45;

// The showcase plays at a viewer's pace, with pauses to read, so a film takes longer than a look
// test's usual 30 seconds.
test.describe.configure({ timeout: 60_000 });

/** The message box, the learner's newest bubble, and the tutor's newest reply. */
function chat(page: Page) {
	return {
		box: page.getByRole("textbox", { name: "Message to the tutor" }),
		composer: page.locator(".composer"),
		lastSaid: () => page.locator(".bubble-learner").last(),
		lastReply: () => page.locator(".tutor-message").last(),
	};
}

/**
 * Plays the conversation before the film starts, behind the curtain: each message goes out at
 * once, and the next waits for the reply that contains its text.
 */
async function before(
	page: Page,
	exchanges: readonly (readonly [said: string, reply: string])[],
): Promise<void> {
	const { box } = chat(page);
	for (const [said, reply] of exchanges) {
		// biome-ignore lint/performance/noAwaitInLoops: each message waits for the reply before it
		await box.fill(said);
		await box.press("Enter");
		await expect(page.getByText(reply).last()).toBeVisible();
	}
	await settled(page);
}

/** Types a message at a learner's pace, without sending it yet. */
async function type(page: Page, text: string): Promise<void> {
	await chat(page).box.pressSequentially(text, { delay: typingDelay });
}

/** Types a message to the tutor at a learner's pace and sends it. */
async function ask(page: Page, text: string): Promise<void> {
	await type(page, text);
	await chat(page).box.press("Enter");
}

/** Answers the question card at `index` at a learner's pace and locks it in with the pointer. */
async function answerCard(
	page: Page,
	index: number,
	text: string,
): Promise<void> {
	const card = page.locator(".ask").nth(index);
	const field = card.getByLabel("Your answer");
	await press(page, field);
	await field.pressSequentially(text, { delay: typingDelay * 2 });
	await press(page, card.getByRole("button", { name: "Lock in" }));
}

/**
 * Opens a visual the way the showcase stages it: the camera steps back before the message goes,
 * so the visual is seen arriving beside the chat; then it frames the control, the hand reaches
 * for it, and the picture it moves joins the frame before the drag.
 */
async function openAndReach(page: Page, message: string): Promise<void> {
	await type(page, message);
	await camera(page);
	await chat(page).box.press("Enter");
	const visual = page.frameLocator("iframe").first();
	await expect(visual.locator(".kit-param")).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	const control = visual.locator(".kit-param");
	await camera(page, control);
	await reachSlider(page);
	await camera(page, await drawing(page), control);
	await page.waitForTimeout(readingPause / 2);
}

/**
 * Points on a circle around `centre`, from `from` to `to` degrees above the horizon, every few
 * degrees: the path a hand takes to swing something in a picture around a point. `leftward` measures
 * the angle from the left, as the sun rises in the east of a drawing.
 */
function swing(
	[cx, cy]: DrawingPoint,
	radius: number,
	from: number,
	to: number,
	leftward = false,
): DrawingPoint[] {
	const side = leftward ? -1 : 1;
	const count = Math.max(1, Math.round(Math.abs(to - from) / 3));
	return Array.from({ length: count }, (_, i) => {
		const angle = ((from + ((to - from) * (i + 1)) / count) * Math.PI) / 180;
		return [
			cx + side * Math.cos(angle) * radius,
			cy - Math.sin(angle) * radius,
		];
	});
}

/**
 * Sends `message`, steps back so the visual is seen arriving, then frames the whole visual and
 * holds while the learner reads what to do with it and sees what moves.
 */
async function openVisual(page: Page, message: string): Promise<void> {
	await type(page, message);
	await camera(page);
	await chat(page).box.press("Enter");
	await expect(
		page.frameLocator("iframe").first().locator(".kit-handle").first(),
	).toBeVisible();
	await settled(page);
	await page.waitForTimeout(readingPause);
	await camera(page, await drawing(page));
	await page.waitForTimeout(readingPause);
}

/** Says `text` through the stand in shell, as the recognizer hears the learner so far. */
async function hear(page: Page, text: string): Promise<void> {
	await page.evaluate(
		(words) => globalThis.lookShell.emit("voice-heard", { text: words }),
		text,
	);
}

/** Milliseconds between spoken words: about 150 words a minute, a calm speaking pace. */
const wordPause = 400;

/**
 * Says `words` after what was `said` already, one word at a time, as the recognizer hears a
 * learner speak: each word adds to the text so far.
 */
async function speak(page: Page, said: string, words: string): Promise<void> {
	let heard = said;
	for (const word of words.split(" ")) {
		heard = heard ? `${heard} ${word}` : word;
		// biome-ignore lint/performance/noAwaitInLoops: the words arrive as the learner says them
		await hear(page, heard);
		await page.waitForTimeout(wordPause);
	}
}

/** Ends a film on a still moment, without a hover highlight caught halfway. */
async function finish(page: Page, layout: Layout): Promise<void> {
	await restPointer(page, layout);
	await settled(page);
	await page.waitForTimeout(readingPause);
}

/** Plays a showcase film on the Mac alone: the README shows only the Mac's. */
function macOnly(layout: Layout): void {
	onlyOn(layout, "mac", "the README shows this film from the Mac");
}

/** Opens the curtain on the chat, framed on the newest exchange and the message box. */
async function openOnChat(page: Page): Promise<void> {
	const { composer, lastSaid, lastReply } = chat(page);
	await camera(page, lastSaid(), lastReply(), composer);
	await openCurtain(page);
	await page.waitForTimeout(readingPause);
}

test(
	"the tutor answers with a picture the learner can play with",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseHero");
		await before(page, [
			["I have a statistics exam in three weeks.", "keep a steady pace"],
			["Both, I think. The essay questions scare me.", "say why they work"],
			[
				"Averages, honestly. They keep tripping me up.",
				"where most of it builds",
			],
		]);
		await openOnChat(page);
		await openAndReach(page, "Why do averages always end up bell shaped?");
		await dragSlider(page, 10);
		const visual = page.frameLocator("iframe").first();
		await expect(visual.getByText("10 dice")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"biology: the tutor reads the learner's notes and finds out what they know",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		// The welcome is where this one starts: it asks for the learner's material.
		await closeCurtain(page);
		await openScene(page, "showcaseNotes");
		const { composer } = chat(page);
		await settled(page);
		await camera(page, chat(page).lastReply(), composer);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		const choosing = page.waitForEvent("filechooser");
		await press(page, page.getByRole("button", { name: "Add material" }));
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
		const card = page.locator(".ask").first();
		await expect(card).toBeVisible();
		await expect(page.getByText(readNotes)).toBeVisible({ timeout: 10_000 });
		await camera(page, page.getByText(readNotes), card);
		await page.waitForTimeout(readingPause);
		await answerCard(page, 0, "In the cytoplasm");
		await expect(page.getByText("need oxygen at the very end")).toBeVisible();
		await expect(card.getByText("Spot on")).toBeVisible();
		await camera(page, card, page.getByText("We can skip that part"));
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"physics: the learner aims a throw by hand to find the furthest angle",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseExplore");
		await before(page, [
			["Can we do projectiles today?", "sideways and upward motion"],
			["Yes, in class last week.", "the sideways part just keeps going"],
			["Okay, I think I follow.", "a puzzle about throwing"],
		]);
		await openOnChat(page);
		await openVisual(page, "What angle throws a ball the furthest?");
		// The hand takes the arrow's tip and swings it up past the best angle, then settles back on it;
		// at 60° the faint arc shows that 30° lands in the same spot.
		await reachHandle(page, "aim");
		await page.waitForTimeout(readingPause / 2);
		const launch: DrawingPoint = [40, 320];
		const tip = 20 * 6;
		await dragHandle(
			page,
			"aim",
			[...swing(launch, tip, 20, 60), ...swing(launch, tip, 60, 45)],
			4200,
		);
		const visual = page.frameLocator("iframe").first();
		await expect(visual.getByText("the furthest it can")).toBeVisible();
		await page.waitForTimeout(readingPause * 1.5);
		await finish(page, layout);
	},
);

test(
	"maths: the learner sends a quadratic from the pad, and the tutor asks for the answer they missed",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcasePad");
		await before(page, [
			["I keep getting stuck on equations.", "Which part trips you up"],
			["Moving things to the other side.", "same thing to both sides"],
			["Okay. Can we just do a few?", "practise until it feels easy"],
		]);
		await openOnChat(page);
		await type(page, "Can we try a quadratic?");
		await camera(page);
		await chat(page).box.press("Enter");
		await expect(page.getByText("I'll look when you send it")).toBeVisible({
			timeout: 15_000,
		});
		await settled(page);
		const pad = page.locator(".pad-lines");
		const send = page.getByRole("button", { name: "Send", exact: true }).last();
		await page.waitForTimeout(readingPause);
		await camera(page, pad, page.getByRole("button", { name: "New line" }));
		// The hand starts the first line; after that the learner presses Enter, as the pad says.
		await press(page, page.getByRole("button", { name: "New line" }));
		const lines = page.locator(".pad-lines math-field");
		const written = ["(x-2)(x-3)=0", "x=2"];
		for (const [index, line] of written.entries()) {
			if (index > 0) {
				// biome-ignore lint/performance/noAwaitInLoops: the learner writes one line after the other
				await page.keyboard.press("Enter");
			}
			await expect(lines).toHaveCount(index + 2);
			await expect(lines.nth(index + 1)).toBeFocused();
			await page.keyboard.type(line, { delay: typingDelay * 3 });
		}
		// The math field draws its own caret, which blinks; a learner who looks up leaves the line.
		await lines.last().evaluate((field) => (field as HTMLElement).blur());
		await page.waitForTimeout(readingPause);
		// Only one of the two answers: the learner sends it, and the tutor asks for the other.
		await camera(page, pad, send);
		await press(page, send);
		await expect(page.getByText("What else could x be")).toBeVisible();
		await settled(page);
		await camera(page, chat(page).lastReply(), chat(page).composer);
		await page.waitForTimeout(readingPause * 1.5);
		await ask(page, "Oh, x = 3 as well.");
		await expect(page.getByText("always look for the second")).toBeVisible();
		await camera(page, chat(page).lastSaid(), chat(page).lastReply());
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"programming: the learner finishes a function, runs it, and the check passes",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseCode");
		await before(page, [
			["I'm learning Python.", "loops, functions, lists"],
			["I've done loops and a bit of functions.", "works on a list"],
			["Sounds good.", "write a small function together"],
		]);
		await openOnChat(page);
		await type(page, "Let me try writing it myself.");
		await camera(page);
		await chat(page).box.press("Enter");
		await expect(page.getByText("Run it whenever you like")).toBeVisible();
		await settled(page);
		await page.waitForTimeout(readingPause);
		// Close enough to read the code: its lines, not the empty editor below them.
		const lines = page.locator(".workspace-editor .cm-line");
		await camera(page, lines.first(), lines.last());
		await page.waitForTimeout(readingPause / 2);
		await press(page, page.getByText("pass", { exact: true }), { twice: true });
		await page.keyboard.type("return sum(len(w) for w in words) / len(words)", {
			delay: typingDelay,
		});
		await page.waitForTimeout(readingPause / 2);
		// The hand goes to Run, and the run's output comes into frame beside it.
		const actions = page.locator(".workspace-actions");
		await camera(page, lines.first(), actions);
		await press(page, page.getByRole("button", { name: "Run" }));
		const result = page.locator(".workspace-result").first();
		await expect(page.getByText("3.0").first()).toBeVisible();
		await camera(page, lines.first(), actions, result);
		await page.waitForTimeout(readingPause);
		await press(page, page.getByRole("button", { name: "Check" }));
		await expect(page.getByText("Check passed").first()).toBeVisible();
		await camera(page, lines.first(), actions, result);
		await page.waitForTimeout(readingPause);
		// Back to the chat, where the tutor has seen the check pass and moved on.
		await expect(
			page.getByText("what should it do with an empty list"),
		).toBeVisible();
		await camera(page, chat(page).lastSaid(), chat(page).lastReply());
		await page.waitForTimeout(readingPause * 1.5);
		await finish(page, layout);
	},
);

test(
	"history: the tutor reads a page and quotes it word for word",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseSources");
		await before(page, [
			["We're doing the printing press in history.", "essay or for an exam"],
			["An essay, due next week.", "exactly where they come from"],
			["Great, that helps.", "What would you like to know"],
		]);
		await openOnChat(page);
		await ask(page, "Why did printing spread so fast after Gutenberg?");
		await expect(page.getByText("Why would cheap type matter")).toBeVisible();
		const quote = page.locator(".source-card").first();
		await expect(quote).toBeVisible();
		await settled(page);
		await camera(page, quote);
		await page.waitForTimeout(readingPause * 2);
		await camera(page, quote, chat(page).lastReply());
		await finish(page, layout);
	},
);

test(
	"chemistry: the learner answers out loud, the sum is worked out, and locks it in by voice",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseVoice");
		await before(page, [
			["Let's do stoichiometry.", "How many moles of water"],
		]);
		const card = page.locator(".ask").first();
		const { composer } = chat(page);
		await camera(page, card, composer);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		await press(page, page.getByRole("button", { name: "Talk" }).first());
		// The words arrive one at a time, at the pace of someone thinking out loud.
		const sum =
			"So thirty six grams divided by eighteen grams per mole, so that's two";
		await speak(page, "", sum);
		await expect(page.locator(".sum-chip").first()).toBeVisible();
		await camera(page, card, page.locator(".voice-sums"), composer);
		await page.waitForTimeout(readingPause);
		// The learner says the words that lock it, with the card in frame, so the lock is seen happen.
		await camera(page, card, composer);
		await speak(page, `${sum}.`, "Lock it in.");
		await expect(card.getByText("Spot on")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await expect(page.getByText("Two moles, exactly")).toBeVisible();
		await camera(page, card, chat(page).lastReply());
		await page.waitForTimeout(readingPause * 1.5);
		await finish(page, layout);
	},
);

test(
	"economics: a wrong answer gets a question back, and what the learner knows is skipped",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseThink");
		await before(page, [
			["Teach me how prices work.", "Does its revenue double"],
		]);
		const card = page.locator(".ask").first();
		const { composer } = chat(page);
		await camera(page, card, composer);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		await answerCard(page, 0, "Yes");
		await expect(page.getByText("what do you think happens")).toBeVisible();
		await camera(page, card, chat(page).lastReply(), composer);
		await page.waitForTimeout(readingPause * 2);
		await type(page, "Fewer people buy it, so revenue might not double");
		await camera(page);
		await chat(page).box.press("Enter");
		await expect(page.getByText("You skipped two steps").first()).toBeVisible();
		await expect(
			page.getByText("when does raising a price pay off"),
		).toBeVisible();
		await settled(page);
		await page.waitForTimeout(readingPause * 2);
		await finish(page, layout);
	},
);

test(
	"astronomy: the learner says what they don't get, and the tutor shows it another way",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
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
		await expect(
			page.getByText("as the sun climbs toward summer"),
		).toBeVisible();
		const visual = page.frameLocator("iframe").first();
		await expect(visual.getByText("Sun at 15°")).toBeVisible();
		await settled(page);
		await page.waitForTimeout(readingPause);
		// The whole picture in frame, then the hand takes the sun and carries it up to summer.
		await camera(page, await drawing(page));
		await page.waitForTimeout(readingPause);
		await reachHandle(page, "sun");
		await page.waitForTimeout(readingPause / 2);
		await dragHandle(page, "sun", swing([345, 300], 230, 15, 62, true), 4200);
		await expect(visual.getByText("Sun at 62°")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await camera(page, lastReply(), composer);
		await ask(page, "That helps. I like it when you show me first.");
		await expect(
			page.getByText("I'll suggest starting with one"),
		).toBeVisible();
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
		// The card says what would change and why: a viewer needs time to read it all.
		await page.waitForTimeout(proposalPause);
		// The learner's yes is seen: the hand goes to the button and presses it.
		await press(page, proposal.getByRole("button", { name: "Yes, do that" }));
		await expect(page.getByText("Pictures first from now on")).toBeVisible();
		// What the press did shows where it happened first, then the camera takes in the reply too.
		await page.waitForTimeout(readingPause);
		await camera(page, page.locator(".teaching-settled").first(), lastReply());
		await page.waitForTimeout(readingPause * 1.5);
		await finish(page, layout);
	},
);

test(
	"networking: a lesson on a paper ends, and the map lights up what the learner learned",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		// The film opens on the map's flight to today's idea, as a lesson starts. No curtain: WebKit's
		// recorder still writes what the curtain hides, in bursts, so the flight would show up late,
		// under the camera's zoom.
		await openScene(page, "showcaseLesson");
		await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
			timeout: 10_000,
		});
		const question = page.getByText("no ground station below it");
		await expect(question).toBeVisible();
		await settled(page);
		const { composer } = chat(page);
		await page.waitForTimeout(readingPause);
		await camera(page, question, composer);
		await page.waitForTimeout(readingPause);
		await ask(
			page,
			"It could pass it to the next satellite until one is over land",
		);
		await camera(page);
		const back = page.getByRole("button", { name: "Back to chat" });
		await expect(back).toBeEnabled({ timeout: 10_000 });
		await expect(page.getByText("2 more ideas are yours")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"spike e1: the lesson film without the camera",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		// The film opens on the map's flight to today's idea, as a lesson starts. No curtain: WebKit's
		// recorder still writes what the curtain hides, in bursts, so the flight would show up late,
		// under the camera's zoom.
		await openScene(page, "showcaseLesson");
		await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
			timeout: 10_000,
		});
		const question = page.getByText("no ground station below it");
		await expect(question).toBeVisible();
		await settled(page);
		await page.waitForTimeout(readingPause);
		await page.waitForTimeout(readingPause);
		await ask(
			page,
			"It could pass it to the next satellite until one is over land",
		);
		const back = page.getByRole("button", { name: "Back to chat" });
		await expect(back).toBeEnabled({ timeout: 10_000 });
		await expect(page.getByText("2 more ideas are yours")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"spike e2: the lesson film with the camera on body",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		// The film opens on the map's flight to today's idea, as a lesson starts. No curtain: WebKit's
		// recorder still writes what the curtain hides, in bursts, so the flight would show up late,
		// under the camera's zoom.
		await openScene(page, "showcaseLesson");
		await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
			timeout: 10_000,
		});
		const question = page.getByText("no ground station below it");
		await expect(question).toBeVisible();
		await settled(page);
		const { composer } = chat(page);
		await page.waitForTimeout(readingPause);
		await cameraOnBody(page, question, composer);
		await page.waitForTimeout(readingPause);
		await ask(
			page,
			"It could pass it to the next satellite until one is over land",
		);
		await cameraOnBody(page);
		const back = page.getByRole("button", { name: "Back to chat" });
		await expect(back).toBeEnabled({ timeout: 10_000 });
		await expect(page.getByText("2 more ideas are yours")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"spike e3: the lesson film when the opening leaves on transitionend",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		// The film opens on the map's flight to today's idea, as a lesson starts. No curtain: WebKit's
		// recorder still writes what the curtain hides, in bursts, so the flight would show up late,
		// under the camera's zoom.
		await openScene(page, "showcaseLesson", {}, { "leave-on-end": "1" });
		await expect(page.getByRole("img", { name: lessonOpening })).toBeHidden({
			timeout: 10_000,
		});
		const question = page.getByText("no ground station below it");
		await expect(question).toBeVisible();
		await settled(page);
		const { composer } = chat(page);
		await page.waitForTimeout(readingPause);
		await camera(page, question, composer);
		await page.waitForTimeout(readingPause);
		await ask(
			page,
			"It could pass it to the next satellite until one is over land",
		);
		await camera(page);
		const back = page.getByRole("button", { name: "Back to chat" });
		await expect(back).toBeEnabled({ timeout: 10_000 });
		await expect(page.getByText("2 more ideas are yours")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"languages, on the phone: a quick question on the go",
	filmed,
	async ({ page, layout }) => {
		onlyOn(layout, "phone", "this one shows learning away from the Mac");
		await closeCurtain(page);
		await openScene(page, "showcasePhone");
		await before(page, [
			["Ten minutes on the train. Anything quick?", "Spanish verbs again"],
			["Quiz me on Spanish verbs", "we eat"],
		]);
		const card = page.locator(".ask").first();
		await camera(page, card, chat(page).composer);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		await answerCard(page, 0, "comemos");
		await expect(page.getByText("Same pattern")).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"models: the learner picks which model teaches them",
	filmed,
	async ({ page, layout }) => {
		macOnly(layout);
		await closeCurtain(page);
		await openScene(page, "showcaseModels");
		await settled(page);
		// The film opens on the corner where the model and the settings live.
		await camera(
			page,
			page.locator(".model-chip"),
			page.getByRole("button", { name: "Settings" }),
		);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		await press(page, page.getByRole("button", { name: "Settings" }));
		await camera(page);
		const settings = page.getByRole("dialog", { name: "Settings" });
		await expect(
			settings.getByRole("heading", { name: "Tutor", level: 2 }),
		).toBeVisible();
		await page.waitForTimeout(readingPause);
		await press(page, settings.getByRole("button", { name: "Change" }).first());
		const list = settings.locator(".model-items").first();
		await expect(settings.getByText("Gemini 2.5 Pro")).toBeVisible();
		await camera(page, list);
		await page.waitForTimeout(readingPause);
		await press(page, settings.getByText("Gemini 2.5 Pro"));
		const thinks = settings.getByText("The tutor thinks with");
		await expect(thinks).toBeVisible();
		await camera(
			page,
			thinks,
			settings.getByRole("button", { name: "Change" }).first(),
		);
		await expect(settings.getByText("Gemini 2.5 Pro").first()).toBeVisible();
		await page.waitForTimeout(readingPause);
		await finish(page, layout);
	},
);

test(
	"phone setup: the Mac shows a code, and the phone scans it",
	filmed,
	async ({ page, layout }) => {
		await closeCurtain(page);
		if (layout === "phone") {
			await openScene(page, "showcasePhone", { link: "unpaired" });
			await expect(page.getByText("Pair with your Mac")).toBeVisible();
			await settled(page);
			await openCurtain(page);
			await page.waitForTimeout(readingPause * 2);
			await finish(page, layout);
			return;
		}
		await openScene(page, "showcaseModels");
		await settled(page);
		// The film opens on the corner where the model and the settings live.
		await camera(
			page,
			page.locator(".model-chip"),
			page.getByRole("button", { name: "Settings" }),
		);
		await openCurtain(page);
		await page.waitForTimeout(readingPause);
		await press(page, page.getByRole("button", { name: "Settings" }));
		await camera(page);
		await press(
			page,
			page
				.getByRole("navigation", { name: "Sections" })
				.getByRole("button", { name: phoneSection }),
		);
		await page.waitForTimeout(readingPause);
		await press(page, page.getByRole("button", { name: "Pair a phone" }));
		const code = page.getByRole("img", {
			name: "Pairing code to scan with your phone",
		});
		await expect(code).toBeVisible();
		// The section's heading and what it says, with the code under them, all of it in frame.
		const phone = page.locator('.settings-pane[data-section="phone"]');
		await camera(
			page,
			phone.locator(".settings-pane-head"),
			phone.locator(".phone-offer"),
		);
		await page.waitForTimeout(readingPause * 2);
		await finish(page, layout);
	},
);
