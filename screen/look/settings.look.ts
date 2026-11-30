import { expect, type Page } from "@playwright/test";
import {
	type Layout,
	onlyOn,
	openScene,
	restPointer,
	showScene,
	still,
	test,
} from "./stage.ts";

/** Opens the settings from the gear, as the learner does, and waits for them. */
async function openSettings(page: Page): Promise<void> {
	await page.getByRole("button", { name: "Settings" }).click();
	await expect(
		page.getByRole("button", { name: "Close settings" }),
	).toBeVisible();
}

/**
 * Opens one section: beside the list on the Mac, on its own on the phone. A section's button
 * reads its name, then its state at a glance.
 */
async function openSection(
	page: Page,
	layout: Layout,
	name: string,
): Promise<void> {
	await page
		.getByRole("navigation", { name: "Sections" })
		.getByRole("button", { name: new RegExp(`^${name}`) })
		.click();
	await expect(
		page.getByRole("dialog", { name: "Settings" }).getByRole("heading", {
			name,
			level: 2,
		}),
	).toBeVisible();
	await restPointer(page, layout);
}

/** Back from a section to the list of them, on the phone; the Mac shows both at once. */
async function backToSections(page: Page, layout: Layout): Promise<void> {
	if (layout === "phone") {
		await page.getByRole("button", { name: "All settings" }).click();
		await expect(
			page.getByRole("navigation", { name: "Sections" }),
		).toBeVisible();
	}
}

/**
 * The sections each layout offers: voice, phones and text size only exist in the Mac app. About
 * you is stilled by the test that forgets from it, and would look the same here.
 */
const sectionsOn: Record<Layout, readonly [string, string][]> = {
	mac: [
		["Tutor", "settings-tutor.png"],
		["Web search", "settings-search.png"],
		["Voice", "settings-voice.png"],
		["Code", "settings-code.png"],
		["Phone", "settings-phone.png"],
		["Text size", "settings-text.png"],
		["Celebrations", "settings-celebrations.png"],
	],
	phone: [
		["Tutor", "settings-tutor.png"],
		["Web search", "settings-search.png"],
		["Code", "settings-code.png"],
		["Celebrations", "settings-celebrations.png"],
	],
};

test("every section of the settings shows where it stands", async ({
	page,
	layout,
}) => {
	await openScene(page, "settings");
	await openSettings(page);
	for (const [name, picture] of sectionsOn[layout]) {
		// biome-ignore lint/performance/noAwaitInLoops: one section at a time, as the learner goes through them
		await openSection(page, layout, name);
		await still(page, picture);
		await backToSections(page, layout);
	}
});

test("forgetting what the tutor remembers asks first", async ({
	page,
	layout,
}) => {
	await openScene(page, "settings");
	await openSettings(page);
	await openSection(page, layout, "About you");
	await page
		.getByRole("button", {
			name: "Forget: Statistics exam on 5 December, written, 3 hours",
		})
		.click();
	await expect(page.getByRole("group", { name: "Forget this?" })).toBeVisible();
	await restPointer(page, layout);
	await still(page, "settings-forget.png");
});

test("the Mac shows a code to pair a phone with", async ({ page, layout }) => {
	onlyOn(layout, "mac", "phones are paired from the Mac");
	await openScene(page, "settings");
	await openSettings(page);
	await openSection(page, layout, "Phone");
	await page.getByRole("button", { name: "Pair a phone" }).click();
	await expect(
		page.getByRole("img", { name: "Pairing code to scan with your phone" }),
	).toBeVisible();
	await restPointer(page, layout);
	await still(page, "settings-pairing.png");
});

test("a bigger text size zooms the whole Mac window", async ({
	page,
	layout,
	browser,
}, testInfo) => {
	onlyOn(layout, "mac", "the phone follows the text size set on the phone");
	const staged = await openScene(page, "settings");
	await openSettings(page);
	await openSection(page, layout, "Text size");
	await page.getByRole("radio", { name: "130%" }).click();
	// The section itself is stilled with every other; what this test shows is the zoom.
	await expect(page.getByRole("radio", { name: "130%" })).toBeChecked();

	// The app zooms its web view as a browser zooms a page: the page gets fewer, bigger pixels.
	// Playwright cannot zoom a page, so a second window opens at that zoom, on the same engine.
	const zoom = await page.evaluate(() => globalThis.lookShell.zoom);
	expect(zoom).toBe(1.3);
	const { use } = testInfo.project;
	const size = use.viewport ?? { width: 1280, height: 800 };
	const zoomed = await browser.newContext({
		// biome-ignore lint/style/useNamingConvention: Playwright names this option baseURL
		...(use.baseURL ? { baseURL: use.baseURL } : {}),
		...(use.userAgent ? { userAgent: use.userAgent } : {}),
		...(use.locale ? { locale: use.locale } : {}),
		...(use.timezoneId ? { timezoneId: use.timezoneId } : {}),
		colorScheme: use.colorScheme ?? "light",
		viewport: {
			width: Math.round(size.width / zoom),
			height: Math.round(size.height / zoom),
		},
		deviceScaleFactor: (use.deviceScaleFactor ?? 1) * zoom,
	});
	const larger = await zoomed.newPage();
	await larger.addInitScript(() =>
		localStorage.setItem("flawlezz.text-size", "1.3"),
	);
	await showScene(larger, staged);
	await expect(
		larger.getByRole("textbox", { name: "Message to the tutor" }),
	).toBeVisible();
	await still(larger, "text-size-zoomed.png");
	await zoomed.close();
});
