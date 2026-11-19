import { describe, expect, test } from "bun:test";
import { extractText, getDocumentProxy } from "unpdf";
import { tinyPdf } from "./tiny-pdf.ts";

async function pagesOf(bytes: Uint8Array): Promise<string[]> {
	const { text } = await extractText(await getDocumentProxy(bytes), {
		mergePages: false,
	});
	return text.map((page) => page.replace(/\s+/g, " ").trim());
}

/** The byte offset of each object as the cross reference table records it, and where it really is. */
function crossReferences(bytes: Uint8Array) {
	const body = new TextDecoder("latin1").decode(bytes);
	const table = body.slice(body.lastIndexOf("xref"));
	const offsets = [...table.matchAll(/^(\d{10}) 00000 n $/gm)].map((m) =>
		Number(m[1]),
	);
	return offsets.map((offset, index) => ({
		recorded: offset,
		actual: body.indexOf(`\n${index + 1} 0 obj\n`) + 1,
	}));
}

describe("tinyPdf", () => {
	test("each page reads back as its text", async () => {
		expect(await pagesOf(tinyPdf(["One.", "", "f(x) = \\alpha (y)"]))).toEqual([
			"One.",
			"",
			"f(x) = \\alpha (y)",
		]);
	});

	test("a word longer than a line is kept whole", async () => {
		const [page = ""] = await pagesOf(tinyPdf([`${"a".repeat(300)} end`]));
		expect(page.replace(/\s/g, "")).toBe(`${"a".repeat(300)}end`);
	});

	test("Latin-1 text reads back and the cross reference points at every object", async () => {
		const bytes = tinyPdf(["Café naïve façade", "Größe"]);
		for (const { recorded, actual } of crossReferences(bytes)) {
			expect(recorded).toBe(actual);
		}
		expect(await pagesOf(bytes)).toEqual(["Café naïve façade", "Größe"]);
	});

	test("text beyond Latin-1 is refused rather than written broken", () => {
		expect(() => tinyPdf(["统计"])).toThrow("cannot write");
	});

	test("a PDF of no pages opens with none", async () => {
		expect(await pagesOf(tinyPdf([]))).toEqual([]);
	});
});
