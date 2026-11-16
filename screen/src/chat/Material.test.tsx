// biome-ignore-all lint/style/useFilenamingConvention: the test is named after Material.tsx, the module it tests
import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import {
	emptyLibrary,
	materialId,
	regionId,
	unitId,
	type Library,
	type Material,
	type Reading,
} from "@flawlezz/protocol";
import { ReadingCard } from "./Material.tsx";
import { noop } from "../noop.ts";

const id = materialId("m1");
const libraryWith = (
	reading: Reading,
	titles: string[] = [],
	regions: string[] = [],
): Library => ({
	materials: [
		{
			id,
			name: "Week 3.pdf",
			kind: "pdf",
			extent: "6 pages",
			reading,
			cost: 0.012,
		} satisfies Material,
	],
	knowledge: {},
	lessons: [],
	facts: [],
	teaching: [],
	units: titles.map((title, index) => ({
		id: unitId(`u${index}`),
		title,
		summary: `About ${title}.`,
		region: regionId(regions[index] ?? "Statistics"),
		needs: [],
		from: [{ material: id, where: "Pages 1 to 6" }],
	})),
	regions: [...new Set(["Statistics", ...regions])].map((name) => ({
		id: regionId(name),
		name,
		island: "Maths",
	})),
});
const card = (library: Library) =>
	renderToStaticMarkup(
		<ReadingCard id={id} library={library} onRetry={noop} />,
	);

describe("ReadingCard", () => {
	test("while reading: where it is, how far, and the newest ideas", () => {
		const out = card(
			libraryWith(
				{ status: "reading", at: "Pages 7 to 12", done: 1, total: 4 },
				["A", "B", "C", "D", "E", "F", "G"],
			),
		);
		expect(out).toContain("Reading</span>");
		expect(out).toContain("Pages 7 to 12");
		expect(out).toContain("width:25%");
		expect(out).toContain('<span class="reading-more">+2</span>');
		expect(out).not.toContain(">A<");
		expect(out).toContain(">G<");
	});

	test("waiting says why", () => {
		expect(card(libraryWith({ status: "waiting" }))).toContain(
			"Starts as soon as a model is connected",
		);
	});

	test("a stopped read says what went wrong and offers to try again", () => {
		const out = card(
			libraryWith({
				status: "stopped",
				problem: "OpenRouter has no credit left.",
				done: 2,
				total: 4,
			}),
		);
		expect(out).toContain("Reading paused");
		expect(out).toContain("OpenRouter has no credit left.");
		expect(out).toContain("Try again");
	});

	test("once read it is one quiet line that opens to the ideas by region", () => {
		const out = card(
			libraryWith(
				{ status: "read" },
				["Sampling", "Standard error", "p values"],
				["Estimation", "Estimation", "Testing"],
			),
		);
		// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
		expect(out).toStartWith('<details class="reading-done"><summary>');
		expect(out).toContain("<strong>Week 3.pdf</strong>: 3 ideas in 2 regions");
		expect(out).toContain("$0.01");
		expect(out).toContain('<span class="reading-ideas-label">Testing</span>');
	});

	test("removed material leaves a note instead of a broken card", () => {
		expect(card(emptyLibrary)).toContain("This material was removed.");
	});
});
