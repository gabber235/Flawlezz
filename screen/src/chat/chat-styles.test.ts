import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";

const CSS_COMMENT = /\/\*[\s\S]*?\*\//g;
const RULE_BLOCK = /([^{}]+)\{([^{}]+)\}/g;
const ZERO_PADDING = /(?:^|;)\s*padding\s*:\s*0\b/;

/** Reads a stylesheet relative to screen/src. */
function readStyle(relativePath: string): string {
	return readFileSync(new URL(`../${relativePath}`, import.meta.url), "utf8");
}

/** Finds the declaration body of a CSS rule matching the exact selector list. */
function ruleBody(css: string, selector: string): string {
	const stripped = css.replace(CSS_COMMENT, "");
	for (const match of stripped.matchAll(RULE_BLOCK)) {
		const rawSelector = match[1]?.trim().replace(/\s+/g, " ");
		if (rawSelector === selector) {
			return match[2] ?? "";
		}
	}
	return "";
}

const iconButtonRules: ReadonlyArray<{ file: string; selector: string }> = [
	{ file: "chat/chat.css", selector: ".settings-gear" },
	{ file: "chat/chat.css", selector: ".composer-add" },
	{ file: "chat/chat.css", selector: ".memory-forget" },
	{ file: "visual/visual.css", selector: ".visual-pane-close" },
	{
		file: "settings/settings.css",
		selector: ".settings-back, .settings-close",
	},
	{ file: "voice/voice.css", selector: ".voice-mic" },
	{ file: "voice/voice.css", selector: ".voice-cancel" },
	{ file: "map/map.css", selector: ".map-zoom button" },
	{ file: "workspace/pad.css", selector: ".pad-color" },
];

describe("chat and screen CSS polish", () => {
	test("fixed size centred icon buttons reset browser default padding", () => {
		for (const { file, selector } of iconButtonRules) {
			const body = ruleBody(readStyle(file), selector);
			expect(body).not.toBe("");
			expect(ZERO_PADDING.test(body)).toBe(true);
		}
	});

	test("tutor tables use ink mixed borders with a stronger header separator", () => {
		const css = readStyle("chat/tutor-text.css");
		const cellRule = ruleBody(css, ".tutor-text th, .tutor-text td");
		const headerRule = ruleBody(css, ".tutor-text th");
		const columnRule = ruleBody(
			css,
			".tutor-text th + th, .tutor-text td + td",
		);

		expect(cellRule).not.toContain("var(--line)");
		expect(cellRule).toContain("var(--ink)");
		expect(headerRule).toContain("border-bottom: 2px solid");
		expect(headerRule).toContain("var(--ink)");
		expect(columnRule).toContain("border-left: 1px solid");
	});
});
