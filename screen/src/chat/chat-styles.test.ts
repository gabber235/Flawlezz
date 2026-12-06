import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";

const CSS_COMMENT = /\/\*[\s\S]*?\*\//g;
const RULE_BLOCK = /([^{}]+)\{([^{}]+)\}/g;
const WHITESPACE = /\s+/g;
const ZERO_PADDING = /(?:^|;)\s*padding\s*:\s*0(?:px)?\s*(?:;|$)/;
const PADDING_SIDE_OVERRIDE =
	/(?:^|;)\s*padding-(?:top|right|bottom|left|inline|block)(?:-(?:start|end))?\s*:/;

/** Reads a stylesheet relative to screen/src. */
function readStyle(relativePath: string): string {
	return readFileSync(new URL(`../${relativePath}`, import.meta.url), "utf8");
}

/** Collects every declaration body matching the exact selector list. */
function ruleBodies(css: string, selector: string): string[] {
	const stripped = css.replace(CSS_COMMENT, "");
	const matches: string[] = [];
	for (const match of stripped.matchAll(RULE_BLOCK)) {
		const rawSelector = match[1]?.trim().replace(WHITESPACE, " ");
		if (rawSelector === selector && match[2]) {
			matches.push(match[2]);
		}
	}
	return matches;
}

const iconButtonRules: readonly { file: string; selector: string }[] = [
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
			const bodies = ruleBodies(readStyle(file), selector);
			expect(bodies.length).toBeGreaterThan(0);
			const combined = bodies.join(";");
			expect(ZERO_PADDING.test(combined)).toBe(true);
			expect(PADDING_SIDE_OVERRIDE.test(combined)).toBe(false);
		}
	});

	test("tutor tables use ink mixed borders with a stronger header separator", () => {
		const css = readStyle("chat/tutor-text.css");
		const cellRule = ruleBodies(css, ".tutor-text th, .tutor-text td").join(
			";",
		);
		const headerRule = ruleBodies(css, ".tutor-text th").join(";");
		const columnRule = ruleBodies(
			css,
			".tutor-text th + th, .tutor-text td + td",
		).join(";");

		expect(cellRule).not.toContain("var(--line)");
		expect(cellRule).toContain("var(--ink)");
		expect(headerRule).toContain("border-bottom: 2px solid");
		expect(headerRule).toContain("var(--ink)");
		expect(columnRule).toContain("border-left: 1px solid");
	});
});
