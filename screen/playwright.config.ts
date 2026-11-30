import process from "node:process";
import { defineConfig, devices } from "@playwright/test";
import type { LookOptions } from "./look/stage.ts";

// The look tests play a learner through the real screen against the stage (a real engine with a
// scripted tutor, engine/src/stage). Each toHaveScreenshot call is a still Fearlezz compares with
// the same test on the base commit, so no pictures are kept in the repository. Fearlezz gives
// every run a free port and a folder for its proof.
const port = Number(process.env.FEARLEZZ_PORT ?? 5180);
const out = process.env.FEARLEZZ_OUT;

// The Mac and iPhone apps draw with Apple's web engine, so the stills do too.
const mac = {
	...devices["Desktop Safari"],
	viewport: { width: 1280, height: 800 },
	layout: "mac",
} as const;

// The iPhone app fills the whole screen, with no browser bars, so the page gets all of it
// (an iPhone 17's screen, where the browser descriptor leaves room for Safari's bars).
const phone = {
	...devices["iPhone 17"],
	viewport: { width: 402, height: 874 },
	layout: "phone",
} as const;

// Each still is named viewport/theme/still (desktop/dark/welcome.png), so the proof host shows
// one screen once, with its viewports and themes as variants of it. Every test is also filmed at
// the size of its screen (Playwright would scale it down to 800 pixels), and a test marked
// `filmed` (look/stage.ts) keeps its film, so a change to how the screen moves shows on its pull
// request as well as one to how it looks.
const stills = out ? `${out}/stills` : "look/.stills";
const variants = [
	{ viewport: "desktop", device: mac },
	{ viewport: "phone", device: phone },
].flatMap(({ viewport, device }) =>
	(["light", "dark"] as const).map((theme) => ({
		name: `${viewport}-${theme}`,
		use: {
			...device,
			colorScheme: theme,
			video: { mode: "on" as const, size: device.viewport },
		},
		snapshotPathTemplate: `${stills}/${viewport}/${theme}/{arg}{ext}`,
	})),
);

export default defineConfig<LookOptions>({
	testDir: "look",
	testMatch: "**/*.look.ts",
	// One at a time: the stage holds one engine, and each scene replaces the one before.
	fullyParallel: false,
	workers: 1,
	forbidOnly: true,
	retries: 0,
	webServer: {
		command: "bun run build && bun ../engine/src/stage/main.ts dist",
		url: `http://127.0.0.1:${port}`,
		// biome-ignore lint/style/useNamingConvention: environment variable names are upper case by convention
		env: { FEARLEZZ_PORT: String(port) },
		reuseExistingServer: false,
		timeout: 120_000,
	},
	use: {
		// biome-ignore lint/style/useNamingConvention: Playwright names this option baseURL
		baseURL: `http://127.0.0.1:${port}`,
		locale: "en-GB",
		timezoneId: "Europe/Amsterdam",
	},
	projects: variants,
	...(out
		? {
				outputDir: `${out}/test-results`,
				reporter: [["line"], ["junit", { outputFile: `${out}/junit.xml` }]],
			}
		: {}),
});
