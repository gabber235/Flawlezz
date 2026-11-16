import { defineConfig, devices } from "@playwright/test";
import process from "node:process";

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
};

export default defineConfig({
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
	projects: [
		{ name: "mac-light", use: { ...mac, colorScheme: "light" } },
		{ name: "mac-dark", use: { ...mac, colorScheme: "dark" } },
	],
	...(out
		? {
				snapshotPathTemplate: `${out}/stills/{projectName}/{arg}{ext}`,
				outputDir: `${out}/test-results`,
				reporter: [["line"], ["junit", { outputFile: `${out}/junit.xml` }]],
			}
		: { snapshotPathTemplate: "look/.stills/{projectName}/{arg}{ext}" }),
});
