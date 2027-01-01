// A small, real PDF with one line of text on each page. An empty string makes a page without
// text that shows a black square, as a scan would.

export function pdfOf(lines: string[]): Uint8Array<ArrayBuffer> {
	const objects: string[] = [];
	const kids = lines.map((_, i) => `${4 + i * 2} 0 R`).join(" ");
	objects.push(
		"<< /Type /Catalog /Pages 2 0 R >>",
		`<< /Type /Pages /Kids [${kids}] /Count ${lines.length} >>`,
		"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
	);
	for (const [i, line] of lines.entries()) {
		const drawn = line
			? `BT /F1 24 Tf 40 700 Td (${line.replace(/[()\\]/g, "\\$&")}) Tj ET`
			: "100 300 400 300 re f";
		objects.push(
			`<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents ${5 + i * 2} 0 R /Resources << /Font << /F1 3 0 R >> >> >>`,
			`<< /Length ${drawn.length} >>\nstream\n${drawn}\nendstream`,
		);
	}
	let out = "%PDF-1.4\n";
	const at = objects.map((body, i) => {
		const start = out.length;
		out += `${i + 1} 0 obj\n${body}\nendobj\n`;
		return start;
	});
	const table = out.length;
	out += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
	out += at.map((n) => `${String(n).padStart(10, "0")} 00000 n \n`).join("");
	out += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${table}\n%%EOF`;
	return new TextEncoder().encode(out);
}
