import { expect, type Page } from "@playwright/test";
import type { LookShell } from "./shell.ts";
import {
	filmed,
	onlyOn,
	openScene,
	restartEngine,
	restPointer,
	say,
	still,
	stopEngine,
	test,
} from "./stage.ts";

const readLine = /^Read estimation-notes\.md: \d+ ideas/;
const turnedAway = /^That didn't work/;
const maxCenterDriftPx = 0.5;

/** Tells the screen where the phone's link to the Mac stands, as the shell does. */
async function setLink(
	page: Page,
	state: Parameters<LookShell["link"]>[0],
): Promise<void> {
	await page.evaluate((next) => globalThis.lookShell.link(next), state);
}

test("a long model name ends in an ellipsis instead of covering the title", async ({
	page,
}) => {
	await openScene(page, "longModelName");
	const chip = page.getByRole("button", { name: /Claude Opus/ });
	const title = page.locator(".chat-title");
	await expect(chip).toBeVisible();
	const chipBox = await chip.boundingBox();
	const titleBox = await title.boundingBox();
	expect(chipBox && titleBox && chipBox.x >= titleBox.x + titleBox.width).toBe(
		true,
	);
	const gear = page.locator(".settings-gear");
	const gearDrift = await gear.evaluate((button) => {
		const icon = button.querySelector("svg");
		if (!icon) {
			return null;
		}
		const buttonRect = button.getBoundingClientRect();
		const iconRect = icon.getBoundingClientRect();
		return {
			x: Math.abs(
				buttonRect.left +
					buttonRect.width / 2 -
					(iconRect.left + iconRect.width / 2),
			),
			y: Math.abs(
				buttonRect.top +
					buttonRect.height / 2 -
					(iconRect.top + iconRect.height / 2),
			),
		};
	});
	expect(gearDrift).not.toBeNull();
	if (gearDrift) {
		expect(gearDrift.x).toBeLessThanOrEqual(maxCenterDriftPx);
		expect(gearDrift.y).toBeLessThanOrEqual(maxCenterDriftPx);
	}
	// Only the bar the name sits in: the rest of the screen is the welcome still.
	await still(page, "long-model-name.png", page.locator(".chat-bar"));
});

test("when the model fails part way through a reply, the learner is told why", async ({
	page,
}) => {
	await openScene(page, "failing");
	await say(page, "What is a standard error?");
	await expect(
		page.getByText("the model's provider is overloaded"),
	).toBeVisible();
	await still(page, "failed-reply.png");
});

test("when the provider refuses a request, the learner is told so", async ({
	page,
}) => {
	await openScene(page, "refusal");
	await say(page, "Write my exam answers for me.");
	await expect(page.getByText("refused to answer it")).toBeVisible();
	await still(page, "refused-reply.png");
});

test(
	"a long reply with long words, an address, a table and code stays inside the chat",
	filmed,
	async ({ page }) => {
		await openScene(page, "long");
		await say(
			page,
			// biome-ignore lint/security/noSecrets: one long unbroken word, to see that it wraps; not a secret
			"Explain it all, with the formula for averageOfTheStandardErrorsAcrossEveryBootstrapResample",
		);
		await expect(page.getByText("Which row surprises you most?")).toBeVisible();
		const tableBorders = await page
			.locator(".tutor-text table")
			.evaluate((table) => {
				const th = table.querySelector("th");
				const td = table.querySelector("td");
				const secondCell = table.querySelector("td + td");
				if (!(th && td && secondCell)) {
					return null;
				}
				const probe = document.createElement("div");
				probe.style.borderBottom = "1px solid var(--line)";
				table.append(probe);
				const lineColor = getComputedStyle(probe).borderBottomColor;
				probe.remove();
				const thStyle = getComputedStyle(th);
				const tdStyle = getComputedStyle(td);
				const secondStyle = getComputedStyle(secondCell);
				return {
					lineColor,
					thBottomWidth: Number.parseFloat(thStyle.borderBottomWidth),
					tdBottomWidth: Number.parseFloat(tdStyle.borderBottomWidth),
					thBottomColor: thStyle.borderBottomColor,
					tdBottomColor: tdStyle.borderBottomColor,
					colDividerWidth: Number.parseFloat(secondStyle.borderLeftWidth),
					colDividerColor: secondStyle.borderLeftColor,
				};
			});
		expect(tableBorders).not.toBeNull();
		if (tableBorders) {
			expect(tableBorders.tdBottomWidth).toBeGreaterThan(0);
			expect(tableBorders.thBottomWidth).toBeGreaterThan(
				tableBorders.tdBottomWidth,
			);
			expect(tableBorders.tdBottomColor).not.toBe("rgba(0, 0, 0, 0)");
			expect(tableBorders.tdBottomColor).not.toBe(tableBorders.lineColor);
			expect(tableBorders.thBottomColor).not.toBe(tableBorders.tdBottomColor);
			expect(tableBorders.colDividerWidth).toBeGreaterThan(0);
			expect(tableBorders.colDividerColor).not.toBe("rgba(0, 0, 0, 0)");
		}
		await still(page, "long-reply-end.png");
		await page
			.getByText("The long way round")
			.evaluate((lead) => lead.scrollIntoView({ block: "start" }));
		await still(page, "long-reply-start.png");
	},
);

test(
	"when the engine goes away the chat says so, and carries on once it is back",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "reply");
		await say(page, "What is a standard error?");
		await expect(page.getByText("four times as many samples")).toBeVisible();

		await stopEngine(page);
		if (layout === "phone") {
			// On the phone the engine is the Mac's: it goes away when the Mac sleeps, and the link says so.
			await setLink(page, "away");
			await expect(page.getByText("is asleep or off")).toBeVisible();
		} else {
			await expect(page.getByText("Reconnecting to the engine")).toBeVisible();
		}
		await still(page, "engine-away.png");

		await restartEngine(page);
		if (layout === "phone") {
			await setLink(page, "connected");
			await expect(page.getByText("is asleep or off")).toBeHidden();
		} else {
			await expect(page.getByText("Reconnecting to the engine")).toBeHidden({
				timeout: 10_000,
			});
		}
		// Back, the chat is the reply still again; the film shows it come back.
		await expect(page.getByText("four times as many samples")).toBeVisible();
	},
);

test(
	"a message sent while the engine is away goes out once it is back",
	filmed,
	async ({ page, layout }) => {
		onlyOn(
			layout,
			"mac",
			"on the phone the link to the Mac decides when the engine is reachable, which the test above pictures",
		);
		await openScene(page, "reply");
		// Connected first (adding material waits for the engine), so the engine goes away from a
		// screen that had it, rather than one still reaching it for the first time.
		await expect(
			page.getByRole("button", { name: "Add material" }),
		).toBeEnabled();
		await stopEngine(page);
		await expect(page.getByText("Reconnecting to the engine")).toBeVisible();
		await say(page, "What is a standard error?");

		await restartEngine(page);
		await expect(page.getByText("four times as many samples")).toBeVisible({
			timeout: 10_000,
		});
		await expect(
			page.getByRole("textbox", { name: "Message to the tutor" }),
		).toHaveValue("");
		// The chat now is the reply still again; the film shows the message wait and go out.
	},
);

test("a phone on a slow link to the Mac says so once", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "phone", "only the phone reaches the engine over a link");
	await openScene(page, "welcome");
	await expect(
		page.getByRole("textbox", { name: "Message to the tutor" }),
	).toBeVisible();
	await setLink(page, "slow");
	await expect(page.getByText("Slow connection")).toBeVisible();
	await still(page, "slow-link.png");
});

test(
	"the learner looks back at an earlier chat",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "earlier");
		await page.getByRole("button", { name: "Earlier" }).click();
		const list = page.getByRole("dialog", { name: "Earlier chats" });
		await expect(list.getByText("I have a statistics exam")).toBeVisible();
		await restPointer(page, layout);
		await still(page, "earlier-list.png");

		await list.getByText("What is a standard error, really?").click();
		await expect(
			page.getByText("It shrinks as you take more samples."),
		).toBeVisible();
		await restPointer(page, layout);
		await still(page, "earlier-chat.png");
	},
);

const notes = [
	"# Week 3: estimation",
	"",
	"The standard error is the spread of an estimate across samples. The sampling distribution is what you would see if you repeated the study many times. The central limit theorem says averages bunch up into a bell shape.",
	"",
	"# Week 4: intervals",
	"",
	"A confidence interval is an estimate plus or minus a margin of error, which is a few standard errors wide.",
].join("\n");

test(
	"the learner adds notes, and the tutor reads them while they talk",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "material");
		const choosing = page.waitForEvent("filechooser");
		await page.getByRole("button", { name: "Add material" }).click();
		await (await choosing).setFiles({
			name: "estimation-notes.md",
			mimeType: "text/markdown",
			buffer: Buffer.from(notes),
		});
		await expect(page.getByText("an exam, or a project?")).toBeVisible();
		const read = page.getByText(readLine);
		await expect(read).toBeVisible({ timeout: 10_000 });
		await restPointer(page, layout);
		await still(page, "material-read.png");

		await read.click();
		await expect(page.getByText("Central limit theorem")).toBeVisible();
		await restPointer(page, layout);
		await still(page, "material-ideas.png");
	},
);

test("a file the tutor cannot read is turned away with a reason", async ({
	page,
	layout,
}) => {
	await openScene(page, "welcome");
	const choosing = page.waitForEvent("filechooser");
	await page.getByRole("button", { name: "Add material" }).click();
	// A PDF in name only: the engine finds nothing it can read in it.
	await (await choosing).setFiles({
		name: "lecture-slides.pdf",
		mimeType: "application/pdf",
		buffer: Buffer.from("not really a PDF"),
	});
	await expect(page.getByText(turnedAway)).toBeVisible();
	await restPointer(page, layout);
	await still(page, "material-unreadable.png");
});

test(
	"the learner answers question cards, and a good answer is marked",
	filmed,
	async ({ page, layout }) => {
		await openScene(page, "asks");
		await say(page, "Find out what I know.");
		const first = page.locator(".ask").first();
		await expect(first.getByText("By what factor")).toBeVisible();
		await still(page, "ask-open.png");

		await first.getByLabel("Your answer").fill("0.5");
		await first.getByRole("button", { name: "Lock in" }).click();
		await expect(
			page.getByText("Why does averaging more samples"),
		).toBeVisible();
		await expect(first.getByText("Spot on")).toBeVisible();
		await restPointer(page, layout);
		await still(page, "ask-marked.png");

		await page
			.locator(".ask")
			.nth(1)
			.getByRole("button", { name: "I don't know" })
			.click();
		await expect(page.getByText("we will get there")).toBeVisible();
		await expect(
			page.getByRole("button", { name: "Start lesson" }),
		).toBeVisible();
		await restPointer(page, layout);
		await still(page, "ask-unsure.png");
	},
);

test("the tutor quotes a page it read, with where the words are from", async ({
	page,
}) => {
	await openScene(page, "sources");
	await say(page, "What does Wikipedia say a standard error is?");
	await expect(page.getByText("but of the averages")).toBeVisible();
	await expect(page.getByText("Wikipedia").first()).toBeVisible();
	await still(page, "source-quote.png");
});

test("a returning learner is greeted with the exam pinned and a next step", async ({
	page,
}) => {
	await openScene(page, "welcomeBack");
	await expect(page.getByText("Welcome back, three weeks to go")).toBeVisible();
	await expect(
		page.getByText("Show a picture before the formula."),
	).toBeVisible();
	await still(page, "welcome-back.png");
	await page.getByText("Why this one?").click();
	await expect(page.getByText("biggest part of your exam")).toBeVisible();
	await still(page, "welcome-back-fold.png");
});

test("a said I don't know shows on the card and locks when the learner says so", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone has no voice yet");
	await openScene(page, "voiceUnsure");
	await say(page, "Find out what I know.");
	const card = page.locator(".ask").first();
	await expect(card.getByText("By what factor")).toBeVisible();
	await page.getByRole("button", { name: "Talk" }).click();
	const heard = (text: string) =>
		page.evaluate(
			(words) => globalThis.lookShell.emit("voice-heard", { text: words }),
			text,
		);
	const unsure = "Hmm, I can't remember it, to be honest. So I don't know.";
	await heard(unsure);
	const marked = card.locator('.ask-dont-know[data-heard="true"]');
	await expect(marked).toBeVisible();
	await restPointer(page, layout);
	await still(page, "ask-heard-unsure.png");

	await heard(`${unsure} Lock it in.`);
	await expect(card.getByText("Not sure yet, and that's fine")).toBeVisible();
	await expect(page.getByText("work it out together")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "ask-said-unsure.png");
});

test("a said I don't know stays on the card when the learner taps stop", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone has no voice yet");
	await openScene(page, "voiceUnsure");
	await say(page, "Find out what I know.");
	const card = page.locator(".ask").first();
	await expect(card.getByText("By what factor")).toBeVisible();
	await page.getByRole("button", { name: "Talk" }).click();
	await page.evaluate(
		(words) => globalThis.lookShell.emit("voice-heard", { text: words }),
		"Hmm, I can't remember it, to be honest. So I don't know.",
	);
	const marked = card.locator('.ask-dont-know[data-heard="true"]');
	await expect(marked).toBeVisible();

	await page.getByRole("button", { name: "Send what you said" }).click();
	await expect(card.getByText("Listening for your answer")).toBeHidden();
	await expect(marked).toBeVisible();
	await expect(card.getByRole("button", { name: "Lock in" })).toBeEnabled();
	await restPointer(page, layout);
	await still(page, "ask-kept-unsure.png");

	await card.getByRole("button", { name: "Lock in" }).click();
	await expect(card.getByText("Not sure yet, and that's fine")).toBeVisible();
	await expect(page.getByText("work it out together")).toBeVisible();
});

test("the learner thinks out loud and the sums they say are written down", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone has no voice yet");
	await openScene(page, "voice");
	await page.getByRole("button", { name: "Talk" }).click();
	const heard = (text: string) =>
		page.evaluate(
			(words) => globalThis.lookShell.emit("voice-heard", { text: words }),
			text,
		);
	await heard(
		"So each box is twelve hundred minus eight hundred and seventy five",
	);
	await heard(
		"So each box is twelve hundred minus eight hundred and seventy five, times three for all of them",
	);
	await expect(page.getByText("all three")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "voice-listening.png");
});
