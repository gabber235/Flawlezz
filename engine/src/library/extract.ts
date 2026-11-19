import type { MaterialKind } from "@flawlezz/protocol";
import { extractText, getDocumentProxy } from "unpdf";

/** About 6,000 tokens: enough context per read, small enough to show progress often. */
const sectionBudget = 24_000;
const fileExtension = /\.([a-z0-9]+)$/;
const beforeHeading = /\n(?=#{1,3} )/;
const headingText = /^#{1,3} +(.+)/;
const paragraphBreak = /\n\n+/;

const imageTypes: Readonly<Record<string, string>> = {
	png: "image/png",
	jpg: "image/jpeg",
	jpeg: "image/jpeg",
	gif: "image/gif",
	webp: "image/webp",
};
const textExtensions = new Set([
	"txt",
	"md",
	"markdown",
	"text",
	"csv",
	"tex",
	"rst",
	"org",
]);

async function extractPdf(bytes: Uint8Array): Promise<Extracted> {
	let pages: string[];
	try {
		const { text } = await extractText(await getDocumentProxy(bytes), {
			mergePages: false,
		});
		pages = text.map((page) => page.replace(/[ \t]+/g, " ").trim());
	} catch (error) {
		throw new MaterialProblem(
			"That PDF could not be opened. It may be damaged or locked with a password.",
			{ cause: error },
		);
	}
	if (pages.every((page) => page.length === 0)) {
		throw new MaterialProblem(
			"That PDF has no text to read; it may be scanned pages. Pictures of pages work instead.",
		);
	}

	const sections: Section[] = [];
	let first = 0;
	let text = "";
	const flush = (last: number) => {
		if (text.trim()) {
			sections.push({
				where:
					first === last
						? `Page ${first + 1}`
						: `Pages ${first + 1} to ${last + 1}`,
				text: text.trim(),
			});
		}
		text = "";
	};
	pages.forEach((page, index) => {
		if (text && text.length + page.length > sectionBudget) {
			flush(index - 1);
			first = index;
		}
		if (!text) {
			first = index;
		}
		if (page) {
			text += `${text ? "\n\n" : ""}[Page ${index + 1}]\n${page}`;
		}
	});
	flush(pages.length - 1);
	return {
		kind: "pdf",
		extent: pages.length === 1 ? "1 page" : `${pages.length} pages`,
		sections,
	};
}

/** Splits notes at their headings, then packs the pieces into sections. */
function extractNotes(raw: string): Extracted {
	const text = raw.replace(/\r\n?/g, "\n").trim();
	if (!text) {
		throw new MaterialProblem("That file is empty.");
	}
	const pieces: { heading?: string | undefined; text: string }[] = [];
	for (const block of text.split(beforeHeading)) {
		// A heading of only spaces names nothing.
		const heading = block.match(headingText)?.[1]?.trim() || undefined;
		// A piece bigger than a section is cut at paragraphs; the heading names its first part.
		for (const [index, part] of cut(block, sectionBudget).entries()) {
			pieces.push({ heading: index === 0 ? heading : undefined, text: part });
		}
	}

	const packed: { heading?: string | undefined; text: string }[] = [];
	for (const piece of pieces) {
		const last = packed.at(-1);
		if (last && last.text.length + piece.text.length <= sectionBudget) {
			last.text += `\n\n${piece.text}`;
		} else {
			packed.push({ ...piece });
		}
	}
	const sections = packed.map((section, index) => ({
		where:
			section.heading ??
			(packed.length === 1
				? "The notes"
				: `Part ${index + 1} of ${packed.length}`),
		text: section.text,
	}));
	return {
		kind: "text",
		extent: sections.length === 1 ? "1 part" : `${sections.length} parts`,
		sections,
	};
}

const isHighSurrogate = (code: number) => code >= 0xd8_00 && code <= 0xdb_ff;

/** Text in the encoding its byte order mark names, else UTF-8: Windows saves "Unicode" notes as UTF-16. */
function decodeText(bytes: Uint8Array): string {
	const [first, second] = bytes;
	let encoding = "utf-8";
	if (first === 0xff && second === 0xfe) {
		encoding = "utf-16le";
	} else if (first === 0xfe && second === 0xff) {
		encoding = "utf-16be";
	}
	return new TextDecoder(encoding).decode(bytes);
}

function cut(text: string, budget: number): string[] {
	if (text.length <= budget) {
		return [text];
	}
	const parts: string[] = [];
	let current = "";
	for (const paragraph of text.split(paragraphBreak)) {
		for (let start = 0; start < paragraph.length; ) {
			let end = start + budget;
			// Cutting between the halves of a surrogate pair would leave two broken characters.
			if (isHighSurrogate(paragraph.charCodeAt(end - 1))) {
				end -= 1;
			}
			const chunk = paragraph.slice(start, end);
			start = end;
			if (current && current.length + chunk.length + 2 > budget) {
				parts.push(current);
				current = "";
			}
			current += `${current ? "\n\n" : ""}${chunk}`;
		}
	}
	if (current) {
		parts.push(current);
	}
	return parts;
}

/** A file as the learner dropped it in. */
export interface IncomingFile {
	readonly name: string;
	/** The type the screen reported; may be empty, then the name's extension decides. */
	readonly mediaType: string;
	readonly bytes: Uint8Array;
}

/** One stretch of material read in one go, and where it sits in the original. */
export interface Section {
	/** In the learner's words: "Pages 4 to 9", "Kinds of tests", "The picture". */
	readonly where: string;
	readonly text?: string;
	readonly image?: { readonly data: string; readonly mimeType: string };
}

export interface Extracted {
	readonly kind: MaterialKind;
	readonly extent: string;
	readonly sections: readonly Section[];
}

/** Material the app cannot take, explained in words for the learner. */
export class MaterialProblem extends Error {
	override readonly name = "MaterialProblem";
}

/** Turns a dropped file into sections to read. Throws a `MaterialProblem` for files it cannot read. */
// biome-ignore lint/suspicious/useAwait: a file it cannot read throws a MaterialProblem; async delivers it as the rejection callers handle.
export async function extract(file: IncomingFile): Promise<Extracted> {
	const extension = file.name.toLowerCase().match(fileExtension)?.[1] ?? "";
	const [mediaType = ""] = file.mediaType.toLowerCase().split(";");
	const type = mediaType.trim();
	if (type === "application/pdf" || extension === "pdf") {
		return extractPdf(file.bytes);
	}
	const imageType =
		type.startsWith("image/") && Object.values(imageTypes).includes(type)
			? type
			: imageTypes[extension];
	if (imageType) {
		return {
			kind: "image",
			extent: "a picture",
			sections: [
				{
					where: "The picture",
					image: {
						data: Buffer.from(file.bytes).toString("base64"),
						mimeType: imageType,
					},
				},
			],
		};
	}
	if (type.startsWith("text/") || textExtensions.has(extension)) {
		return extractNotes(decodeText(file.bytes));
	}
	throw new MaterialProblem(
		`Flawlezz can't read "${file.name}" yet. PDFs, text and Markdown notes, and pictures work.`,
	);
}
