/**
 * The sources the tutor can search and read: Wikipedia and arXiv, free and with no key, and
 * the whole web through the search engine the learner set up. Pages read are kept so a quote
 * from them can be checked word for word.
 */
import { SourceProblem, type Page } from "./page.ts";
import { readWebPage, type Lookup } from "./web-page.ts";

/** Wikipedia asks automated clients to name themselves; this names the app, not the person using it. */
const userAgent = "Flawlezz/0.1 (personal tutor app)";
const pageChars = 20_000;
const languageCode = /^[a-z]{2,3}$/;
const wikipediaHost = /^([a-z]{2,3})\.(?:m\.)?wikipedia\.org$/;
const arxivPath = /^\/(?:abs|pdf)\/([\w./-]+?)(?:v\d+)?(?:\.pdf)?$/;

/** The paper id of an arXiv abstract or PDF address, without its version. */
function arxivId(address: URL): string | undefined {
	if (!address.host.endsWith("arxiv.org")) {
		return undefined;
	}
	return address.pathname.match(arxivPath)?.[1];
}

/** The entries of an arXiv Atom feed: id, title, summary. Enough of a reader for this one, well known format. */
function entries(
	xml: string,
): { id: string; title: string; summary: string }[] {
	return [...xml.matchAll(/<entry>([\s\S]*?)<\/entry>/g)].map(
		([, body = ""]) => {
			const field = (name: string) =>
				plain(
					body.match(new RegExp(`<${name}[^>]*>([\\s\\S]*?)</${name}>`))?.[1] ??
						"",
				);
			return {
				id: field("id"),
				title: field("title"),
				summary: field("summary"),
			};
		},
	);
}

/** Text without markup, entities decoded and spaces collapsed. */
function plain(html: string): string {
	return html
		.replace(/<[^>]+>/g, "")
		.replace(/&quot;/g, '"')
		.replace(/&#0?39;/g, "'")
		.replace(/&lt;/g, "<")
		.replace(/&gt;/g, ">")
		.replace(/&amp;/g, "&")
		.replace(/\s+/g, " ")
		.trim();
}

/** Text compared the way quotes are: differences a PDF or a model introduce without changing words are ignored. */
const quoteKey = (value: string) =>
	value
		.replace(/\u00ad/g, "")
		.replace(/(\w)-\s*\n\s*(\w)/g, "$1$2")
		.replace(/[\u2018\u2019\u201b]/g, "'")
		.replace(/[\u201c\u201d\u201f]/g, '"')
		.replace(/[\u2010-\u2015]/g, "-")
		.replace(/\s+/g, " ")
		.trim()
		.toLowerCase();

/** Where `quote` starts in `text`, compared as `quoteKey` does, or -1. Too short a quote never matches. */
function quoteIndex(text: string, quote: string): number {
	const wanted = quoteKey(quote).replace(/^["']|["']$/g, "");
	return wanted.length >= 8 ? quoteKey(text).indexOf(wanted) : -1;
}

export type OpenSource = "wikipedia" | "arxiv" | "web";

export interface SearchHit {
	readonly title: string;
	readonly url: string;
	readonly snippet: string;
}

export interface OpenSources {
	search: (
		where: OpenSource,
		query: string,
		language?: string,
	) => Promise<readonly SearchHit[]>;
	/** Reads a Wikipedia article, an arXiv abstract, or any public web page, by its address. */
	read: (url: string) => Promise<Page>;
}

export interface OpenSourcesOptions {
	readonly fetch?: typeof fetch;
	/** Searches the whole web. Without it, only Wikipedia and arXiv can be searched. */
	readonly web?: { search: (query: string) => Promise<readonly SearchHit[]> };
	readonly lookup?: Lookup;
}

export function openSources({
	fetch: fetcher = fetch,
	web,
	lookup,
}: OpenSourcesOptions = {}): OpenSources {
	const get = async (url: string) => {
		const response = await fetcher(url, {
			headers: {
				"user-agent": userAgent,
				accept: "application/json, application/atom+xml",
			},
			signal: AbortSignal.timeout(15_000),
		});
		if (!response.ok) {
			throw new SourceProblem(
				`${new URL(url).host} answered ${response.status}`,
			);
		}
		return response;
	};
	async function searchWikipedia(query: string, language: string) {
		const lang = languageCode.test(language) ? language : "en";
		const url = `https://${lang}.wikipedia.org/w/api.php?action=query&list=search&format=json&srlimit=6&srsearch=${encodeURIComponent(query)}`;
		const data = (await (await get(url)).json()) as {
			query?: { search?: { title: string; snippet: string }[] };
		};
		return (data.query?.search ?? []).map((hit) => ({
			title: hit.title,
			url: `https://${lang}.wikipedia.org/wiki/${encodeURIComponent(hit.title.replaceAll(" ", "_"))}`,
			snippet: plain(hit.snippet),
		}));
	}

	async function searchArxiv(query: string) {
		const url = `https://export.arxiv.org/api/query?max_results=6&search_query=${encodeURIComponent(`all:${query}`)}`;
		return entries(await (await get(url)).text()).map(
			({ id, title, summary }) => ({
				title,
				url: id.replace("http://", "https://"),
				snippet: summary.slice(0, 240),
			}),
		);
	}

	async function readWikipedia(language: string, title: string): Promise<Page> {
		const api = `https://${language}.wikipedia.org/w/api.php?action=query&prop=extracts&explaintext=1&redirects=1&format=json&titles=${encodeURIComponent(title)}`;
		const data = (await (await get(api)).json()) as {
			query?: {
				pages?: Record<
					string,
					{ title?: string; extract?: string; missing?: string }
				>;
			};
		};
		const [page] = Object.values(data.query?.pages ?? {});
		if (!page || page.missing !== undefined || !page.extract) {
			throw new SourceProblem(`Wikipedia has no article "${title}"`);
		}
		return {
			url: `https://${language}.wikipedia.org/wiki/${encodeURIComponent((page.title ?? title).replaceAll(" ", "_"))}`,
			site: `${language}.wikipedia.org`,
			title: page.title ?? title,
			text: page.extract.slice(0, pageChars),
		};
	}

	async function readArxiv(id: string): Promise<Page> {
		const [entry] = entries(
			await (
				await get(
					`https://export.arxiv.org/api/query?id_list=${encodeURIComponent(id)}`,
				)
			).text(),
		);
		if (!entry) {
			throw new SourceProblem(`arXiv has no paper ${id}`);
		}
		return {
			url: `https://arxiv.org/abs/${id}`,
			site: "arxiv.org",
			title: entry.title,
			text: `${entry.title}\n\n${entry.summary}`,
		};
	}

	return {
		search(where, query, language = "en") {
			if (where === "web") {
				return web
					? web.search(query)
					: Promise.reject(
							new SourceProblem("Searching the whole web is not set up."),
						);
			}
			return where === "wikipedia"
				? searchWikipedia(query, language)
				: searchArxiv(query);
		},
		// biome-ignore lint/suspicious/useAwait: `new URL` throws on a malformed address; async makes that the rejection callers handle.
		async read(url) {
			const address = new URL(url);
			const [, language] = address.host.match(wikipediaHost) ?? [];
			if (language !== undefined && address.pathname.startsWith("/wiki/")) {
				return readWikipedia(
					language,
					decodeURIComponent(address.pathname.slice("/wiki/".length)),
				);
			}
			const paper = arxivId(address);
			if (paper) {
				return readArxiv(paper);
			}
			return readWebPage(url, {
				fetch: fetcher,
				...(lookup ? { lookup } : {}),
			});
		},
	};
}

/**
 * Whether `quote` appears word for word in `text`. Differences a PDF or a model introduce
 * without changing words are ignored: spacing, line break hyphens, curly quotes and dashes, case.
 */
export const quotes = (text: string, quote: string) =>
	quoteIndex(text, quote) >= 0;

/** The page a quote is on, from the [Page N] marks PDF text carries, if there are any before it. */
export function pageOf(text: string, quote: string): number | undefined {
	const at = quoteIndex(text, quote);
	if (at < 0) {
		return undefined;
	}
	const marks = [
		...quoteKey(text)
			.slice(0, at)
			.matchAll(/\[page (\d+)\]/g),
	];
	const last = marks.at(-1);
	return last ? Number(last[1]) : undefined;
}
