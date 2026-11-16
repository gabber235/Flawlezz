import { describe, expect, test } from "bun:test";
import { layoutChat } from "./chat-layout.ts";

const layout = (...texts: string[]) => {
	const { texts: out, pinned } = layoutChat(
		texts.map((text, index) => ({ id: `t${index + 1}`, text, turn: 0 })),
	);
	return {
		texts: texts.map((_, index) => out.get(`t${index + 1}`)),
		pinned: pinned.map((block) => block.text),
	};
};

const next = (body: string, flags = "") =>
	`:::card[Up next]{#next${flags}}\n${body}\n:::`;

describe("layoutChat", () => {
	test("text without named blocks is left as it is", () => {
		expect(layout("Hello **there**.", ":::card\nNo name.\n:::")).toEqual({
			texts: ["Hello **there**.", ":::card\nNo name.\n:::"],
			pinned: [],
		});
	});

	test("writing a named block again updates the first one in place", () => {
		const { texts } = layout(
			`Intro.\n\n${next("Sampling")}\n\nOutro.`,
			`Good.\n\n${next("Confidence intervals")}`,
		);
		expect(texts[0]).toBe(
			`Intro.\n\n${next("Confidence intervals")}\n\nOutro.`,
		);
		expect(texts[1]).toBe("Good.\n\n:soft[Updated above: Up next]");
	});

	test("a pinned block leaves the flow and shows its newest version on top", () => {
		const { texts, pinned } = layout(
			`A.\n\n${next("Sampling", " pin")}`,
			next("Intervals"),
		);
		expect(pinned).toEqual([next("Intervals")]);
		expect(texts).toEqual(["A.\n\n", ""]);
	});

	test("an empty block with a flag changes the earlier one without new content", () => {
		expect(layout(next("Sampling"), ":::card{#next pin}\n:::").pinned).toEqual([
			next("Sampling"),
		]);
		const folded = layout(
			next("Sampling"),
			"Moving on.\n\n:::card{#next fold}\n:::",
		);
		expect(folded.texts).toEqual([
			`::::more[Up next]\n${next("Sampling")}\n::::`,
			"Moving on.\n\n",
		]);
		expect(
			layout(next("Sampling"), ":::card{#next remove}\n:::").texts,
		).toEqual(["", ""]);
	});

	test("a pin sticks through updates until unpin; new content unfolds and brings back", () => {
		const { texts, pinned } = layout(
			next("Sampling", " pin"),
			next("Intervals"),
			next("Tests"),
		);
		expect(pinned).toEqual([next("Tests")]);
		expect(texts).toEqual(["", "", ""]);
		const unpinned = layout(
			next("Sampling", " pin"),
			":::card{#next unpin}\n:::",
		);
		expect(unpinned).toEqual({
			texts: [next("Sampling", " pin"), ""],
			pinned: [],
		});
		expect(
			layout(next("A"), ":::card{#next fold}\n:::", next("B")).texts[0],
		).toBe(next("B"));
		expect(
			layout(next("A"), ":::card{#next remove}\n:::", next("B")).texts[0],
		).toBe(next("B"));
	});

	test("a block still streaming in already updates its first place", () => {
		const { texts } = layout(
			next("Sampling"),
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			":::card[Up next]{#next}\nConfid",
		);
		// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
		expect(texts[0]).toBe(":::card[Up next]{#next}\nConfid");
	});

	test("folding wraps with a longer fence than any inside", () => {
		// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
		const nested = "::::card[Outer]{#o}\n:::more[x]\ny\n:::\n::::";
		expect(layout(nested, ":::card{#o fold}\n:::").texts[0]).toBe(
			`:::::more[Outer]\n${nested}\n:::::`,
		);
	});

	test("a block rewritten after the learner spoke comes forward, and stays there when the learner speaks again", () => {
		const first = {
			id: "a",
			text: "Hi.\n\n:::card[Up next]{#next}\nCLT\n:::",
			turn: 0,
		};
		const second = {
			id: "b",
			text: "Here it is.\n\n:::card[Up next]{#next}\nCLT, 20 minutes\n:button[Start]\n:::",
			turn: 1,
		};
		const card =
			":::card[Up next]{#next}\nCLT, 20 minutes\n:button[Start]\n:::";
		for (const later of [[], [{ id: "c", text: "On we go.", turn: 2 }]]) {
			const { texts } = layoutChat([first, second, ...later]);
			expect(texts.get("a")).toBe("Hi.\n\n");
			expect(texts.get("b")).toBe(`Here it is.\n\n${card}`);
		}
	});

	test("a block rewritten in the same turn stays where it first appeared", () => {
		const { texts } = layoutChat([
			{ id: "a", text: ":::card[Up next]{#next}\nCLT\n:::", turn: 1 },
			{
				id: "b",
				text: ":::card[Up next]{#next}\nCLT, 20 minutes\n:::",
				turn: 1,
			},
		]);
		expect(texts.get("a")).toBe(
			":::card[Up next]{#next}\nCLT, 20 minutes\n:::",
		);
		expect(texts.get("b")).toBe(":soft[Updated above: Up next]");
	});
});
