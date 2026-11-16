// biome-ignore-all lint/style/useFilenamingConvention: the test is named after Listening.tsx, the module it tests
import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import { LiveWords, SaidBubble } from "./Listening.tsx";

describe("LiveWords", () => {
	test("marks the words the answer came from, the newest time they were said", () => {
		const out = renderToStaticMarkup(
			<LiveWords words="two, or maybe two then" mark="two" />,
		);
		expect(out).toContain(
			'two, or maybe <mark class="voice-mark">two</mark> then',
		);
	});

	test("shows the words plainly without a mark, or when the mark is not in them", () => {
		expect(renderToStaticMarkup(<LiveWords words="um, two" />)).toContain(
			">um, two</p>",
		);
		expect(
			renderToStaticMarkup(<LiveWords words="um, two" mark="three" />),
		).toContain(">um, two</p>");
	});
});

describe("SaidBubble", () => {
	test("shows what was said with an answer, folded until it is known to be long", () => {
		const out = renderToStaticMarkup(
			<SaidBubble words="It stays at 300, because the allowance can grow." />,
		);
		expect(out).toContain('aria-label="What you said with your answer"');
		expect(out).toContain("It stays at 300, because the allowance can grow.");
		expect(out).not.toContain("data-open");
	});
});
