// Reads PDFs in the browser for lib/pdf_text_web.dart.
import * as pdfjs from "./pdfjs/pdf.min.js";

pdfjs.GlobalWorkerOptions.workerSrc = new URL(
	"./pdfjs/pdf.worker.min.js",
	import.meta.url,
).href;

async function open(bytes, read) {
	// The reader takes the bytes away from the page, which needs them again.
	const task = pdfjs.getDocument({ data: bytes.slice(), useSystemFonts: true });
	try {
		return await read(await task.promise);
	} finally {
		await task.destroy();
	}
}

export const pages = (bytes) =>
	open(bytes, async (pdf) => {
		const pages = [];
		for (let number = 1; number <= pdf.numPages; number++) {
			const page = await pdf.getPage(number);
			const { items } = await page.getTextContent();
			pages.push(
				items
					.map(({ str, hasEOL }) => (str ?? "") + (hasEOL ? "\n" : ""))
					.join(""),
			);
			page.cleanup();
		}
		return pages;
	});
