import { describe, expect, test } from "bun:test";
import { extract, MaterialProblem } from "./extract.ts";
import { tinyPdf } from "./tiny-pdf.ts";
import { defined } from "../test-support.ts";

const file = (name: string, content: string | Uint8Array, mediaType = "") => ({
	name,
	mediaType,
	bytes:
		typeof content === "string" ? new TextEncoder().encode(content) : content,
});

describe("extract", () => {
	test("reads a PDF page by page, marking where each page starts", async () => {
		const extracted = await extract(
			file(
				"intro.pdf",
				tinyPdf(["Testing finds bugs.", "", "Proofs show their absence."]),
			),
		);
		expect(extracted.kind).toBe("pdf");
		expect(extracted.extent).toBe("3 pages");
		expect(extracted.sections).toHaveLength(1);
		expect(defined(extracted.sections[0]).where).toBe("Pages 1 to 3");
		expect(defined(extracted.sections[0]).text).toContain(
			"[Page 1]\nTesting finds bugs.",
		);
		expect(defined(extracted.sections[0]).text).toContain(
			"[Page 3]\nProofs show their absence.",
		);
	});

	test("splits a long PDF into sections of whole pages", async () => {
		const page = "word ".repeat(1500);
		const extracted = await extract(
			file("book.pdf", tinyPdf([page, page, page, page, page])),
		);
		expect(extracted.sections.map((s) => s.where)).toEqual([
			"Pages 1 to 3",
			"Pages 4 to 5",
		]);
	});

	test("a PDF without text is explained, not read as empty", async () => {
		await expect(extract(file("scan.pdf", tinyPdf(["", ""])))).rejects.toThrow(
			MaterialProblem,
		);
		await expect(
			extract(file("broken.pdf", "%PDF-1.4 nonsense")),
		).rejects.toThrow("could not be opened");
	});

	test("splits notes at headings and names sections after them", async () => {
		const long = "A sentence about tests. ".repeat(700);
		const extracted = await extract(
			file("notes.md", `# Unit tests\n${long}\n\n## Mutation testing\n${long}`),
		);
		expect(extracted.kind).toBe("text");
		expect(extracted.sections.map((s) => s.where)).toEqual([
			"Unit tests",
			"Mutation testing",
		]);
	});

	test("short notes are one section", async () => {
		const extracted = await extract(
			file("todo.txt", "Learn the chain rule.\r\nThen practise.", "text/plain"),
		);
		expect(extracted).toEqual({
			kind: "text",
			extent: "1 part",
			sections: [
				{ where: "The notes", text: "Learn the chain rule.\nThen practise." },
			],
		});
	});

	test("a picture is one section the model looks at", async () => {
		const extracted = await extract(
			file("board.JPG", new Uint8Array([1, 2, 3])),
		);
		expect(extracted).toEqual({
			kind: "image",
			extent: "a picture",
			sections: [
				{
					where: "The picture",
					image: { data: "AQID", mimeType: "image/jpeg" },
				},
			],
		});
	});

	test("other files are refused with what does work", async () => {
		await expect(
			extract(file("song.mp3", new Uint8Array([0]), "audio/mpeg")),
		).rejects.toThrow(
			'Flawlezz can\'t read "song.mp3" yet. PDFs, text and Markdown notes, and pictures work.',
		);
	});
});
