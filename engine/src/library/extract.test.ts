import { describe, expect, test } from "bun:test";
import { defined } from "../test-support.ts";
import { extract, MaterialProblem } from "./extract.ts";
import { tinyPdf } from "./tiny-pdf.ts";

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

/** Written as a code point, since a formatter turns the escape into an invisible character. */
const bom = String.fromCodePoint(0xfe_ff);
const loneSurrogate =
	/[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]/;

describe("extract odd notes", () => {
	test("empty and blank notes are refused, a byte order mark alone included", async () => {
		const contents = ["", "  \n\r\n\t ", bom, new Uint8Array()];
		await Promise.all(
			contents.map((content) =>
				expect(extract(file("empty.md", content))).rejects.toThrow(
					"That file is empty.",
				),
			),
		);
	});

	test("a heading of only spaces does not name its section", async () => {
		const extracted = await extract(file("notes.md", "#    \nbody"));
		expect(extracted.sections.map((s) => s.where)).toEqual(["The notes"]);
	});

	test("a long run of emoji is cut between characters, never inside one", async () => {
		const extracted = await extract(file("a.txt", `x${"🙂".repeat(30_000)}`));
		expect(extracted.sections.length).toBeGreaterThan(1);
		for (const section of extracted.sections) {
			expect(loneSurrogate.test(defined(section.text))).toBe(false);
		}
		expect(extracted.sections.map((s) => s.text).join("")).toBe(
			`x${"🙂".repeat(30_000)}`,
		);
	});

	test("huge text without breaks is cut into sections that keep every character", async () => {
		const text = "统".repeat(50_000);
		const extracted = await extract(file("a.txt", text));
		expect(extracted.extent).toBe("3 parts");
		expect(extracted.sections.map((s) => s.where)).toEqual([
			"Part 1 of 3",
			"Part 2 of 3",
			"Part 3 of 3",
		]);
		expect(extracted.sections.map((s) => s.text).join("")).toBe(text);
	});

	test("notes saved as UTF-16 by Windows read as their words", async () => {
		const words = "Kansrekening ü 统计";
		const little = new Uint8Array([
			0xff,
			0xfe,
			...new Uint8Array(Uint16Array.from(words, (c) => c.charCodeAt(0)).buffer),
		]);
		const big = new Uint8Array([
			0xfe,
			0xff,
			...[...words].flatMap((c) => [
				c.charCodeAt(0) >> 8,
				c.charCodeAt(0) & 0xff,
			]),
		]);
		const read = await Promise.all(
			[little, big].map((bytes) => extract(file("notes.txt", bytes))),
		);
		for (const extracted of read) {
			expect(extracted.sections).toEqual([{ where: "The notes", text: words }]);
		}
	});

	test("a UTF-8 byte order mark is not part of the text", async () => {
		const extracted = await extract(file("a.md", `${bom}# Title\nbody`));
		expect(extracted.sections).toEqual([
			{ where: "Title", text: "# Title\nbody" },
		]);
	});

	test("bytes that are not UTF-8 read as replacement characters, not a failure", async () => {
		const extracted = await extract(
			file("a.txt", new Uint8Array([0x61, 0xc3, 0x28, 0x62])),
		);
		expect(defined(extracted.sections[0]).text).toBe("a�(b");
	});

	test("only level one to three headings split, and only with a space after the marks", async () => {
		const long = "Words. ".repeat(2000);
		const extracted = await extract(
			file(
				"a.md",
				`# One\n${long}\n#### Four\nA line.\n#Tag\nA line.\n### Three\n${long}`,
			),
		);
		expect(extracted.sections.map((s) => s.where)).toEqual(["One", "Three"]);
	});

	test("unicode headings name their sections, and old Mac line endings split too", async () => {
		const long = "Zin. ".repeat(3000);
		const extracted = await extract(
			file("a.md", `# Kansrekening 统计 🙂\r${long}\r## Ελληνικά\r${long}`),
		);
		expect(extracted.sections.map((s) => s.where)).toEqual([
			"Kansrekening 统计 🙂",
			"Ελληνικά",
		]);
	});

	test("the media type decides when the name has no extension", async () => {
		expect(
			(await extract(file("notes", "hello", "TEXT/Markdown; charset=UTF-8")))
				.kind,
		).toBe("text");
		expect(
			(await extract(file("scan", new Uint8Array([1]), "image/webp"))).sections,
		).toEqual([
			{ where: "The picture", image: { data: "AQ==", mimeType: "image/webp" } },
		]);
		await expect(extract(file("x", "<svg/>", "image/svg+xml"))).rejects.toThrow(
			MaterialProblem,
		);
	});

	test("a name that is only an extension, or has a path, still reads by its extension", async () => {
		expect((await extract(file(".md", "hello"))).kind).toBe("text");
		expect((await extract(file("../../etc/notes.TXT", "hello"))).kind).toBe(
			"text",
		);
		await expect(extract(file("passwd", "root:x:0:0"))).rejects.toThrow(
			MaterialProblem,
		);
	});
});

describe("extract odd PDFs", () => {
	test("an empty or truncated PDF is explained as damaged", async () => {
		const whole = tinyPdf(["Some text."]);
		await Promise.all(
			[new Uint8Array(), whole.slice(0, 20)].map((bytes) =>
				expect(extract(file("a.pdf", bytes))).rejects.toThrow(
					"could not be opened",
				),
			),
		);
	});

	test("a PDF of no pages has no text to read", async () => {
		await expect(extract(file("a.pdf", tinyPdf([])))).rejects.toThrow(
			"no text to read",
		);
	});

	test("the media type makes a PDF of a file with another name", async () => {
		const extracted = await extract(
			file("download", tinyPdf(["Hello."]), "application/pdf"),
		);
		expect(extracted.sections).toEqual([
			{ where: "Page 1", text: "[Page 1]\nHello." },
		]);
	});

	test("a page bigger than a section is a section of its own", async () => {
		const big = "word ".repeat(6000);
		const extracted = await extract(
			file("a.pdf", tinyPdf(["Small.", big, "Small too."])),
		);
		expect(extracted.sections.map((s) => s.where)).toEqual([
			"Page 1",
			"Page 2",
			"Page 3",
		]);
	});

	test("Latin-1 text and runs of spaces come through tidied", async () => {
		const extracted = await extract(
			file("a.pdf", tinyPdf(["Café   naïve \t façade"])),
		);
		expect(defined(extracted.sections[0]).text).toBe(
			"[Page 1]\nCafé naïve façade",
		);
	});
});
