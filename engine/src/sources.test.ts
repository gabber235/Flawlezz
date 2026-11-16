import { describe, expect, test } from "bun:test";
import { openSources, pageOf, quotes } from "./sources.ts";
import { defined } from "./test-support.ts";

const dutchWikipediaSearch = /nl\.wikipedia\.org\/w\/api\.php.*list=search/;
const wikipediaExtract = /prop=extracts/;
const arxivPaper = /id_list=2101\.00001/;
const statsSite = /stats\.example/;

/** Answers each address by the first matching pattern, and records what was asked. */
function fakeFetch(routes: [RegExp, string][]) {
	const asked: { url: string; agent: string | null }[] = [];
	const fetcher = ((input: string | URL | Request, init?: RequestInit) => {
		const url = String(input);
		asked.push({ url, agent: new Headers(init?.headers).get("user-agent") });
		const body = routes.find(([pattern]) => pattern.test(url))?.[1];
		return Promise.resolve(
			body === undefined
				? new Response("no", { status: 404 })
				: new Response(body),
		);
	}) as typeof fetch;
	return { fetcher, asked };
}

describe("quotes", () => {
	test("matches word for word, ignoring what PDFs and models change without changing words", () => {
		const text =
			"The standard error of the mean is σ/√n. Larger sam-\nples give “tighter” estimates.";
		expect(quotes(text, 'larger samples give "tighter" estimates')).toBe(true);
		expect(quotes(text, "The  standard error\nof the mean")).toBe(true);
		expect(quotes(text, "Larger samples give tighter estimates")).toBe(false);
		expect(quotes(text, "mean")).toBe(false);
	});
});

test("a quote's page comes from the page marks before it", () => {
	const text =
		"[Page 2]\nIntro text here.\n\n[Page 3]\nThe standard error is sigma over root n.";
	expect(pageOf(text, "standard error is sigma")).toBe(3);
	expect(pageOf(text, "Intro text here")).toBe(2);
	expect(
		pageOf("No marks at all in this text.", "marks at all"),
	).toBeUndefined();
});

describe("openSources", () => {
	test("searches Wikipedia in the asked language, naming the app and not the person", async () => {
		const { fetcher, asked } = fakeFetch([
			[
				dutchWikipediaSearch,
				JSON.stringify({
					query: {
						search: [
							{
								title: "Standaardfout",
								snippet:
									// biome-ignore lint/security/noSecrets: HTML from a search result, not a secret.
									'De <span class="searchmatch">standaardfout</span> &amp; meer',
							},
						],
					},
				}),
			],
		]);
		const hits = await openSources({ fetch: fetcher }).search(
			"wikipedia",
			"standaardfout",
			"nl",
		);
		expect(hits).toEqual([
			{
				title: "Standaardfout",
				url: "https://nl.wikipedia.org/wiki/Standaardfout",
				snippet: "De standaardfout & meer",
			},
		]);
		expect(defined(asked[0]).agent).toBe("Flawlezz/0.1 (personal tutor app)");
	});

	test("reads a Wikipedia article as plain text, and an arXiv abstract", async () => {
		const { fetcher } = fakeFetch([
			[
				wikipediaExtract,
				JSON.stringify({
					query: {
						pages: {
							"1": {
								title: "Standard error",
								extract: "The standard error is...",
							},
						},
					},
				}),
			],
			[
				arxivPaper,
				"<feed><entry><id>http://arxiv.org/abs/2101.00001v2</id><title>On Means</title><summary> We study means. </summary></entry></feed>",
			],
		]);
		const sources = openSources({ fetch: fetcher });
		expect(
			await sources.read("https://en.wikipedia.org/wiki/Standard_error"),
		).toEqual({
			url: "https://en.wikipedia.org/wiki/Standard_error",
			site: "en.wikipedia.org",
			title: "Standard error",
			text: "The standard error is...",
		});
		expect(
			await sources.read("https://arxiv.org/abs/2101.00001v2"),
		).toMatchObject({
			site: "arxiv.org",
			title: "On Means",
			text: "On Means\n\nWe study means.",
		});
	});

	test("reads other public pages as web pages, and never a private address", async () => {
		const article = `<html><head><title>Standard error explained</title></head><body><nav>Home | Menu</nav><article><h1>Standard error</h1><p>${"The standard error shrinks as the sample grows. ".repeat(12)}</p></article><footer>Cookies</footer></body></html>`;
		const { fetcher, asked } = fakeFetch([[statsSite, article]]);
		const lookup = async (host: string) =>
			host === "stats.example" ? ["93.184.216.34"] : ["192.168.1.10"];
		const html = (async (input: string | URL | Request, init?: RequestInit) => {
			const response = await fetcher(input, init);
			return new Response(response.body, {
				status: response.status,
				headers: { "content-type": "text/html; charset=utf-8" },
			});
		}) as typeof fetch;
		const sources = openSources({ fetch: html, lookup });
		const page = await sources.read("https://stats.example/se");
		expect(page).toMatchObject({
			site: "stats.example",
			title: "Standard error explained",
		});
		expect(
			page.text.startsWith("Standard error\n\nThe standard error shrinks"),
		).toBe(true);
		expect(page.text).not.toContain("Menu");
		await expect(sources.read("http://router.home/admin")).rejects.toThrow(
			"not a public web address",
		);
		await expect(
			sources.read("http://127.0.0.1:50431/setup"),
		).rejects.toThrow();
		await expect(sources.read("file:///etc/passwd")).rejects.toThrow(
			"Only web pages",
		);
		expect(asked.map((a) => a.url)).toEqual(["https://stats.example/se"]);
	});

	test("searches the web only when a web search is set up", async () => {
		await expect(openSources().search("web", "standard error")).rejects.toThrow(
			"not set up",
		);
		const web = {
			search: async (query: string) => [
				{ title: query, url: "https://a.example", snippet: "" },
			],
		};
		expect(await openSources({ web }).search("web", "standard error")).toEqual([
			{ title: "standard error", url: "https://a.example", snippet: "" },
		]);
	});
});
