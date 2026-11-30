import { expect } from "@playwright/test";
import {
	filmed,
	onlyOn,
	openScene,
	restPointer,
	still,
	test,
} from "./stage.ts";

const europe = /Europe/;

test("a new learner is asked to connect a model first", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone never connects a model itself");
	await openScene(page, "connect");
	await expect(page.getByText("OpenRouter").first()).toBeVisible();
	await still(page, "connect.png");
});

test("a phone whose Mac has no tutor yet asks to set it up there", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "phone", "the Mac connects the model itself");
	await openScene(page, "connect");
	await expect(
		page.getByText("Set up the tutor on your Mac first."),
	).toBeVisible();
	await still(page, "phone-set-up-on-mac.png");
});

test("a phone that was never paired shows how to pair with the Mac", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "phone", "only a phone pairs");
	await openScene(page, "welcome", { link: "unpaired" });
	await expect(page.getByText("Pair with your Mac")).toBeVisible();
	await still(page, "phone-pair.png");
});

test("connecting through the browser waits for the learner to come back", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone never connects a model itself");
	await openScene(page, "connect");
	await page.getByRole("button", { name: "Connect with OpenRouter" }).click();
	await expect(page.getByText("Browser on another device?")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "connect-browser.png");
});

test("a key the provider refuses is turned away with its reason", async ({
	page,
	layout,
}) => {
	onlyOn(layout, "mac", "the phone never connects a model itself");
	await openScene(page, "connectRefused");
	await page
		.getByRole("button", { name: "I already have an OpenRouter key" })
		.click();
	const key = page.getByLabel("Your OpenRouter key");
	await expect(key).toBeVisible();
	await restPointer(page, layout);
	await still(page, "connect-key.png");

	await key.fill("sk-or-not-a-real-key");
	await page.getByRole("button", { name: "Connect", exact: true }).click();
	await expect(page.getByText("did not accept that key")).toBeVisible();
	await restPointer(page, layout);
	await still(page, "connect-refused.png");
});

test(
	"another provider asks its own questions, then the learner picks a model",
	filmed,
	async ({ page, layout }) => {
		onlyOn(layout, "mac", "the phone never connects a model itself");
		await openScene(page, "connect");
		await page
			.getByRole("button", {
				name: "Use ChatGPT, Claude, Gemini or another provider",
			})
			.click();
		await page.getByRole("button", { name: "Amazon Bedrock" }).click();
		await expect(
			page.getByRole("button", { name: "Paste a key" }),
		).toBeVisible();
		await restPointer(page, layout);
		await still(page, "connect-providers.png");

		await page.getByRole("button", { name: "Paste a key" }).click();
		await expect(page.getByRole("button", { name: europe })).toBeVisible();
		await restPointer(page, layout);
		await still(page, "connect-region.png");

		await page.getByRole("button", { name: europe }).click();
		await page.getByLabel("Your Amazon Bedrock key").fill("aws-test-key");
		await page.getByRole("button", { name: "Connect", exact: true }).click();
		await expect(page.getByText("Pick the tutor's model")).toBeVisible();
		await restPointer(page, layout);
		await still(page, "choose-model.png");
	},
);
