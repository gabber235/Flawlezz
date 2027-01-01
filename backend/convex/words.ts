/** The words to search for in what someone typed: Convex takes 16, and splits at more than spaces. */
export const searchWords = (text: string): string[] =>
	(text.match(/[\p{L}\p{M}\p{N}]+/gu) ?? []).slice(0, 16);
