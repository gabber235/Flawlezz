/**
 * Builds a small valid PDF with the text of each page, for tests. Text is Latin-1, the most the
 * font's one byte encoding holds; other characters throw.
 */
export function tinyPdf(pages: readonly string[]): Uint8Array {
	const objects: string[] = [];
	const kids = pages.map((_, index) => `${4 + index * 2} 0 R`).join(" ");
	objects.push("<< /Type /Catalog /Pages 2 0 R >>");
	objects.push(`<< /Type /Pages /Kids [${kids}] /Count ${pages.length} >>`);
	objects.push(
		"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
	);
	for (const text of pages) {
		const page = 4 + objects.length - 3;
		// Short lines with a tiny font: pdf.js skips text outside the page.
		// A word longer than a line is cut, not dropped.
		const lines = (text.match(/.{1,120}(\s|$)|.{1,120}/g) ?? []).map(
			(line) => `(${line.replace(/[\\()]/g, (c) => `\\${c}`)}) Tj T*`,
		);
		const stream = text
			? `BT /F1 1 Tf 1 TL 10 780 Td ${lines.join(" ")} ET`
			: "";
		objects.push(
			`<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 3 0 R >> >> /Contents ${page + 1} 0 R >>`,
		);
		objects.push(
			`<< /Length ${stream.length} >>\nstream\n${stream}\nendstream`,
		);
	}
	let body = "%PDF-1.4\n";
	const offsets: number[] = [];
	objects.forEach((object, index) => {
		offsets.push(body.length);
		body += `${index + 1} 0 obj\n${object}\nendobj\n`;
	});
	const xref = body.length;
	body += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n${offsets.map((o) => `${String(o).padStart(10, "0")} 00000 n \n`).join("")}`;
	body += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
	// One byte per character, so the string offsets in the cross reference table are byte offsets.
	return Uint8Array.from(body, (character) => {
		const code = character.charCodeAt(0);
		if (code > 0xff) {
			throw new Error(`tinyPdf cannot write "${character}"`);
		}
		return code;
	});
}
