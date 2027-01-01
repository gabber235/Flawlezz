"use node";
// Draws pages of a PDF as they look, for a tutor that wants to see a diagram, a formula or a
// scan. Node has the memory for a large PDF. A page is drawn once and kept (convex/documents.ts).

import { PDFiumLibrary } from "@hyzyla/pdfium/inline";
import { v } from "convex/values";
import { encode } from "jpeg-js";
import { internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import { internalAction } from "./_generated/server.js";

/** The longest side in pixels, as the app sends its pictures: handwriting stays readable. */
const side = 1568;
const quality = 82;

/** The pages `numbers` of a PDF, counted from 1, as JPEGs. */
export async function drawPages(
	pdf: Uint8Array,
	numbers: number[],
): Promise<Map<number, Uint8Array<ArrayBuffer>>> {
	const library = await PDFiumLibrary.init({ disableBase64Warning: true });
	try {
		const document = await library.loadDocument(pdf);
		try {
			const drawn = new Map<number, Uint8Array<ArrayBuffer>>();
			for (const number of numbers) {
				const page = document.getPage(number - 1);
				const { originalWidth, originalHeight } = page.getOriginalSize();
				const image = await page.render({
					scale: side / Math.max(originalWidth, originalHeight),
					render: "bitmap",
				});
				page.close();
				drawn.set(number, new Uint8Array(encode(image, quality).data));
			}
			return drawn;
		} finally {
			document.destroy();
		}
	} finally {
		library.destroy();
	}
}

/** Where each of `pages` can be seen. One the document does not have is left out. */
export const draw = internalAction({
	args: { materialId: v.id("materials"), pages: v.array(v.number()) },
	returns: v.array(v.object({ number: v.number(), url: v.string() })),
	handler: async (ctx, { materialId, pages }) => {
		const known: {
			file: Id<"_storage"> | null;
			pages: { number: number; picture: Id<"_storage"> | null }[];
		} = await ctx.runQuery(internal.documents.drawn, { materialId, pages });
		const pictures = new Map(known.pages.map((p) => [p.number, p.picture]));
		const missing = known.pages.filter((p) => !p.picture).map((p) => p.number);
		if (missing.length && known.file) {
			const pdf = await ctx.storage.get(known.file);
			if (pdf) {
				const drawn = await drawPages(
					new Uint8Array(await pdf.arrayBuffer()),
					missing,
				);
				for (const [number, jpeg] of drawn) {
					const picture = await ctx.storage.store(
						new Blob([jpeg], { type: "image/jpeg" }),
					);
					pictures.set(
						number,
						await ctx.runMutation(internal.documents.keepPicture, {
							materialId,
							number,
							picture,
						}),
					);
				}
			}
		}
		const seen = await Promise.all(
			[...pictures].map(async ([number, picture]) => {
				const url = picture && (await ctx.storage.getUrl(picture));
				return url ? [{ number, url }] : [];
			}),
		);
		return seen.flat();
	},
});
