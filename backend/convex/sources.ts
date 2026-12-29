// Search over free public sources for the tutor: Wikipedia for explanations, Crossref for
// scholarly records. Neither needs a key. Requests go to these fixed hosts only, and carry
// nothing but the search terms: no learner, lesson or account data. What every search shares
// (terms, outcomes, deadlines, links) lives here too; web.ts searches the whole web.

import { z } from "zod";

export const collections = ["encyclopedia", "scholarly"] as const;

/** The Wikipedias the tutor can search. Closed, because the code becomes part of a host name. */
export const languages = [
	"en",
	"ar",
	"cs",
	"da",
	"de",
	"el",
	"es",
	"fi",
	"fr",
	"he",
	"hi",
	"hu",
	"id",
	"it",
	"ja",
	"ko",
	"nl",
	"no",
	"pl",
	"pt",
	"ro",
	"ru",
	"sv",
	"tr",
	"uk",
	"vi",
	"zh",
] as const;

const maxTerms = 100;
const maxWords = 12;
// An address, a link or a long number (phone, account) is never a subject. This catches slips;
// a name still looks like any other word, so the tutor's instructions carry the rest.
const personal = /@|:\/\/|\bwww\.|(?:\d[\s().+-]*){9,}/i;

/** Search terms for a public service: a short subject, without search operators. */
export const searchTerms = z
	.string()
	.refine((terms) => !personal.test(terms), {
		message:
			"Search for a general subject only, without addresses, links or long numbers.",
	})
	.transform((terms) =>
		terms
			.replace(/[^\p{L}\p{M}\p{N}\s'’.,&+#()/-]/gu, " ")
			.replace(/\s+/g, " ")
			.trim(),
	)
	.refine(
		(terms) =>
			/[\p{L}\p{N}]/u.test(terms) &&
			terms.length <= maxTerms &&
			terms.split(" ").length <= maxWords,
		{
			message: `Use 1 to ${maxWords} words and at most ${maxTerms} characters.`,
		},
	);

export type Search = {
	/** Checked by searchTerms. */
	terms: string;
	collection: (typeof collections)[number];
	language: (typeof languages)[number];
};

export type Source = {
	title: string;
	/** A Markdown link, ready to cite. Its address is built or checked here. */
	link: string;
	/** Authors, year and publication, when the collection has them. */
	details?: string;
	/** The start of the article or abstract. Absent when the collection has none. */
	excerpt?: string;
};

export type SearchOutcome =
	| { status: "found"; sources: Source[]; summary?: string }
	| { status: "nothing" }
	| { status: "failed"; reason: "timeout" | "busy" | "unavailable" };

const maxSources = 4;
const maxExcerpt = 600;
const maxBytes = 512 * 1024;
// Crossref often takes 4 to 10 seconds.
const defaultTimeoutMs = 12_000;

export class SearchFailure extends Error {
	readonly reason: "timeout" | "busy" | "unavailable";
	constructor(
		reason: "timeout" | "busy" | "unavailable",
		message: string,
		options?: ErrorOptions,
	) {
		super(message, options);
		this.reason = reason;
	}
}

/** Searches one free collection. */
export const searchSources = (
	search: Search,
	options: { signal?: AbortSignal | undefined; timeoutMs?: number } = {},
): Promise<SearchOutcome> =>
	searchOutcome(search.collection, async () => ({
		sources:
			search.collection === "encyclopedia"
				? wikipediaSources(
						await getJson(wikipediaUrl(search), options),
						search.language,
					)
				: crossrefSources(await getJson(crossrefUrl(search), options)),
	}));

/**
 * Runs a search. One that fails, takes too long or answers with something unreadable is an
 * outcome, not an exception, so the tutor can say so and go on.
 */
export async function searchOutcome(
	place: string,
	search: () => Promise<{ sources: Source[]; summary?: string }>,
): Promise<SearchOutcome> {
	try {
		const found = await search();
		return found.sources.length > 0
			? { status: "found", ...found }
			: { status: "nothing" };
	} catch (error) {
		// The message names the host and cause, never the search terms.
		const reason =
			error instanceof SearchFailure ? error.reason : "unavailable";
		console.warn(
			`Source search failed (${place}, ${reason})`,
			error instanceof SearchFailure ? error.message : "unreadable answer",
		);
		return { status: "failed", reason };
	}
}

function wikipediaUrl({ terms, language }: Search): URL {
	const url = new URL(`https://${language}.wikipedia.org/w/api.php`);
	url.search = new URLSearchParams({
		action: "query",
		format: "json",
		formatversion: "2",
		generator: "search",
		gsrsearch: terms,
		gsrnamespace: "0",
		gsrlimit: String(maxSources),
		prop: "extracts",
		exintro: "1",
		explaintext: "1",
		exchars: String(maxExcerpt),
		exlimit: String(maxSources),
	}).toString();
	return url;
}

function crossrefUrl({ terms }: Search): URL {
	const url = new URL("https://api.crossref.org/works");
	url.search = new URLSearchParams({
		"query.bibliographic": terms,
		rows: String(maxSources),
		select: "DOI,title,author,issued,container-title,abstract",
	}).toString();
	return url;
}

const getJson = (
	url: URL,
	options: { signal?: AbortSignal | undefined; timeoutMs?: number },
): Promise<unknown> =>
	withDeadline(url.host, (signal) => readJson(url, signal), {
		timeoutMs: defaultTimeoutMs,
		...options,
	});

/** Runs work that stops when the caller cancels, and fails once `timeoutMs` passed. */
export async function withDeadline<T>(
	name: string,
	work: (signal: AbortSignal) => Promise<T>,
	{
		signal,
		timeoutMs,
	}: { signal?: AbortSignal | undefined; timeoutMs: number },
): Promise<T> {
	const controller = new AbortController();
	const cancel = () => controller.abort();
	if (signal?.aborted) cancel();
	signal?.addEventListener("abort", cancel);
	let timer: ReturnType<typeof setTimeout> | undefined;
	const expired = new Promise<never>((_, reject) => {
		timer = setTimeout(() => {
			reject(new SearchFailure("timeout", `${name} took too long`));
			cancel();
		}, timeoutMs);
	});
	try {
		return await Promise.race([work(controller.signal), expired]);
	} finally {
		clearTimeout(timer);
		signal?.removeEventListener("abort", cancel);
	}
}

async function readJson(url: URL, signal: AbortSignal): Promise<unknown> {
	let response: Response;
	try {
		response = await fetch(url, {
			headers: {
				Accept: "application/json",
				"User-Agent": "Flawlezz/1.0 (https://github.com/gabber235/Flawlezz)",
			},
			// Neither API redirects; following one could lead to another host.
			redirect: "error",
			signal,
		});
	} catch (cause) {
		throw new SearchFailure("unavailable", `${url.host} was not reached`, {
			cause,
		});
	}
	if (!response.ok) {
		await response.body?.cancel();
		throw new SearchFailure(
			response.status === 429 ? "busy" : "unavailable",
			`${url.host} answered ${response.status}`,
		);
	}
	return JSON.parse(await boundedText(response, url.host));
}

async function boundedText(response: Response, host: string): Promise<string> {
	if (!response.body) return "";
	const reader = response.body.getReader();
	const decoder = new TextDecoder();
	let text = "";
	let bytes = 0;
	while (true) {
		const { done, value } = await reader.read();
		if (done) return text + decoder.decode();
		bytes += value.byteLength;
		if (bytes > maxBytes) {
			await reader.cancel();
			throw new SearchFailure("unavailable", `${host} sent too much`);
		}
		text += decoder.decode(value, { stream: true });
	}
}

// Wikipedia reports a refused search as an `error` in a 200 answer, and leaves `query` out when
// nothing matched.
const wikipediaAnswer = z.object({
	error: z.never().optional(),
	query: z.object({ pages: z.array(z.unknown()) }).optional(),
});
const wikipediaPage = z.object({
	title: z.string().min(1),
	index: z.number(),
	extract: z.string().optional(),
});

function wikipediaSources(
	answer: unknown,
	language: Search["language"],
): Source[] {
	return (wikipediaAnswer.parse(answer).query?.pages ?? [])
		.flatMap((page) => wikipediaPage.safeParse(page).data ?? [])
		.sort((a, b) => a.index - b.index)
		.slice(0, maxSources)
		.map((page) =>
			source({
				title: page.title,
				url: `https://${language}.wikipedia.org/wiki/${encoded(page.title.replaceAll(" ", "_"))}`,
				excerpt: page.extract,
			}),
		);
}

const crossrefAnswer = z.object({
	message: z.object({ items: z.array(z.unknown()) }),
});
const crossrefWork = z.object({
	DOI: z.string().regex(/^10\.\d{4,9}\/\S{1,200}$/),
	title: z.array(z.string()).min(1),
	author: z
		.array(z.object({ family: z.string().optional() }))
		.optional()
		.catch(undefined),
	issued: z
		.object({ "date-parts": z.array(z.array(z.number().nullable())) })
		.optional()
		.catch(undefined),
	"container-title": z.array(z.string()).optional().catch(undefined),
	abstract: z.string().optional().catch(undefined),
});

function crossrefSources(answer: unknown): Source[] {
	return crossrefAnswer
		.parse(answer)
		.message.items.flatMap((work) => crossrefWork.safeParse(work).data ?? [])
		.slice(0, maxSources)
		.map((work) => {
			const authors = (work.author ?? []).flatMap((a) => a.family ?? []);
			return source({
				title: work.title[0] ?? "",
				url: `https://doi.org/${work.DOI.split("/").map(encoded).join("/")}`,
				details: [
					authors.slice(0, 3).join(", ") +
						(authors.length > 3 ? " et al." : ""),
					work.issued?.["date-parts"][0]?.[0],
					work["container-title"]?.[0],
				]
					.filter(Boolean)
					.join("; "),
				excerpt: work.abstract,
			});
		});
}

// A public host name: no IP address, no bare name such as localhost.
const publicHost = /^(?:[a-z0-9-]+\.)+[a-z][a-z0-9-]*$/;
const maxAddress = 1500;

/**
 * A page found on the web, with its cleaned address, or null when that address is not a plain
 * https page on a public host. The app applies the same rule before it offers a link.
 */
export function webSource(found: {
	url: string;
	title?: string | undefined;
	excerpt?: string | undefined;
}): { url: string; source: Source } | null {
	if (!URL.canParse(found.url)) return null;
	const url = new URL(found.url);
	if (
		url.protocol !== "https:" ||
		url.username ||
		url.password ||
		url.port ||
		!publicHost.test(url.hostname)
	)
		return null;
	url.hash = "";
	for (const name of [...url.searchParams.keys()])
		if (name.startsWith("utm_")) url.searchParams.delete(name);
	const address = url.href.replace(/[!'()*]/g, percent);
	if (address.length > maxAddress) return null;
	return {
		url: address,
		source: source({
			title: found.title?.trim() || url.hostname,
			url: address,
			excerpt: found.excerpt,
		}),
	};
}

function source(found: {
	title: string;
	url: string;
	details?: string;
	excerpt?: string | undefined;
}): Source {
	// Square brackets would end the link's label early, or start markup of the app's own.
	const title =
		plain(found.title, 200).replaceAll("[", "(").replaceAll("]", ")") ||
		"Untitled";
	const details = plain(found.details ?? "", 200);
	const excerpt = plain(found.excerpt ?? "", maxExcerpt);
	return {
		title,
		link: `[${title}](${found.url})`,
		...(details ? { details } : {}),
		...(excerpt ? { excerpt } : {}),
	};
}

const percent = (c: string) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`;

/** Percent encoding that also covers the characters that would end a Markdown link. */
const encoded = (text: string) =>
	encodeURIComponent(text.toWellFormed()).replace(/[!'()*]/g, percent);

const entities: Record<string, string> = {
	"&lt;": "<",
	"&gt;": ">",
	"&quot;": '"',
	"&#39;": "'",
	"&nbsp;": " ",
	"&amp;": "&",
};

/** One line of text without tags, control characters or invisible formatting, cut to `max`. */
function plain(text: string, max: number): string {
	const line = text
		.replace(/<\/?[a-z][^>]*>/gi, " ")
		.replace(/&(?:lt|gt|quot|#39|nbsp|amp);/g, (e) => entities[e] ?? e)
		.replace(/[\p{Cc}\p{Cf}\s]+/gu, " ")
		.trim();
	const letters = [...line];
	return letters.length > max ? `${letters.slice(0, max).join("")}…` : line;
}
