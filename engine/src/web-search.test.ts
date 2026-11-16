import { describe, expect, test } from "bun:test";
import { memorySettings } from "./settings.ts";
import { defined, memoryKeychain } from "./test-support.ts";
import { duckDuckGoHits, startWebSearch } from "./web-search.ts";

const braveApi = /api\.search\.brave\.com/;
const duckDuckGo = /html\.duckduckgo\.com/;
const openRouter = /openrouter\.ai/;

/** Answers each request by the first route whose pattern matches its address, and records the requests. */
function fakeFetch(
	routes: [
		RegExp,
		(request: { url: string; init?: RequestInit }) => Response,
	][],
) {
	const asked: { url: string; init?: RequestInit }[] = [];
	const fetcher = ((input: string | URL | Request, init?: RequestInit) => {
		const request = { url: String(input), ...(init ? { init } : {}) };
		asked.push(request);
		return Promise.resolve(
			routes.find(([pattern]) => pattern.test(request.url))?.[1](request) ??
				new Response("no", { status: 404 }),
		);
	}) as typeof fetch;
	return { fetcher, asked };
}

const header = (init: RequestInit | undefined, name: string) =>
	new Headers(init?.headers).get(name);

const braveAnswer = (request: { init?: RequestInit }) =>
	header(request.init, "x-subscription-token") === "good-brave"
		? Response.json({
				web: {
					results: [
						{
							title: "Standard <strong>error</strong>",
							url: "https://stats.example/se",
							description: "How &amp; why",
						},
					],
				},
			})
		: new Response("unauthorized", { status: 401 });

async function setUp(
	options: {
		provider?: { provider: string; key: string };
		routes?: Parameters<typeof fakeFetch>[0];
	} = {},
) {
	const keyOf = async (provider: string) =>
		options.provider?.provider === provider ? options.provider.key : undefined;
	const keychain = memoryKeychain();
	const settings = memorySettings();
	const { fetcher, asked } = fakeFetch(
		options.routes ?? [[braveApi, braveAnswer]],
	);
	const web = await startWebSearch({
		keychain,
		settings,
		fetch: fetcher,
		apiKey: keyOf,
	});
	return { web, keychain, settings, asked };
}

describe("web search", () => {
	test("with nothing set up it searches DuckDuckGo from this Mac", async () => {
		const page = `<a rel="nofollow" class="result__a" href="https://stats.example/se">Standard error &amp; more</a><a class="result__snippet" href="https://stats.example/se">The <b>standard</b> error</a>`;
		const { web } = await setUp({
			routes: [[duckDuckGo, () => new Response(page)]],
		});
		expect(web.setup).toMatchObject({ chosen: "auto", using: "duckduckgo" });
		expect(await web.search("standard error")).toEqual([
			{
				title: "Standard error & more",
				url: "https://stats.example/se",
				snippet: "The standard error",
			},
		]);
	});

	test("a key is tried with one search before it is kept, and the engine is then used", async () => {
		const { web, keychain, settings } = await setUp();
		const rejected = await web.execute({
			type: "set-search-key",
			engine: "brave",
			key: "wrong",
		});
		expect(rejected).toMatchObject({
			ok: false,
			error: { code: "key-rejected" },
		});
		expect(web.setup.problem).toBe(
			"Brave Search did not accept that key. Copy it again from its site.",
		);
		expect(keychain.entries.size).toBe(0);

		expect(
			await web.execute({
				type: "set-search-key",
				engine: "brave",
				key: " good-brave \n",
			}),
		).toEqual({ ok: true });
		expect(keychain.entries.get("search-brave")).toBe("good-brave");
		expect(web.setup).toMatchObject({ chosen: "brave", using: "brave" });
		expect(web.setup.problem).toBeUndefined();
		expect(settings.current().search).toEqual({ chosen: "brave" });
		expect(await web.search("standard error")).toEqual([
			{
				title: "Standard error",
				url: "https://stats.example/se",
				snippet: "How & why",
			},
		]);
	});

	test("forgetting the chosen engine's key goes back to auto", async () => {
		const { web, keychain } = await setUp();
		await web.execute({
			type: "set-search-key",
			engine: "brave",
			key: "good-brave",
		});
		expect(
			await web.execute({ type: "forget-search-key", engine: "brave" }),
		).toEqual({ ok: true });
		expect(keychain.entries.size).toBe(0);
		expect(web.setup).toMatchObject({ chosen: "auto", using: "duckduckgo" });
	});

	test("OpenRouter searches on its own key, and only while OpenRouter is connected, whatever the tutor's model", async () => {
		const answer = Response.json({
			choices: [
				{
					message: {
						annotations: [
							{
								type: "url_citation",
								// biome-ignore lint/style/useNamingConvention: OpenRouter's response field.
								url_citation: {
									url: "https://stats.example/se",
									title: "SE",
									content: "The standard\n error",
								},
							},
						],
					},
				},
			],
		});
		const { web, asked } = await setUp({
			provider: { provider: "openrouter", key: "sk-or" },
			routes: [[openRouter, () => answer]],
		});
		expect(
			await web.execute({ type: "choose-search", engine: "openrouter" }),
		).toMatchObject({ ok: false, error: { code: "search-not-ready" } });

		web.aiChanged(["openrouter"]);
		expect(web.setup.using).toBe("openrouter");
		expect(await web.search("standard error")).toEqual([
			{
				title: "SE",
				url: "https://stats.example/se",
				snippet: "The standard error",
			},
		]);
		expect(header(defined(asked[0]).init, "authorization")).toBe(
			"Bearer sk-or",
		);

		web.aiChanged(["anthropic", "openrouter"]);
		expect(web.setup.using).toBe("openrouter");
		web.aiChanged(["anthropic"]);
		expect(web.setup.using).toBe("duckduckgo");
	});

	test("auto prefers a saved key over OpenRouter, and a choice that stops being ready falls back to auto", async () => {
		const { web } = await setUp({
			provider: { provider: "openrouter", key: "sk-or" },
		});
		web.aiChanged(["openrouter"]);
		await web.execute({ type: "choose-search", engine: "openrouter" });
		await web.execute({
			type: "set-search-key",
			engine: "brave",
			key: "good-brave",
		});
		await web.execute({ type: "choose-search", engine: "auto" });
		expect(web.setup.using).toBe("brave");
		await web.execute({ type: "choose-search", engine: "openrouter" });
		web.aiChanged([]);
		expect(web.setup).toMatchObject({ chosen: "openrouter", using: "brave" });
	});

	test("when the engine in use fails, the next ready one answers", async () => {
		const page = `<a class="result__a" href="https://stats.example/se">SE</a>`;
		const { web } = await setUp({
			provider: { provider: "openrouter", key: "sk-or" },
			routes: [
				[openRouter, () => new Response("busy", { status: 429 })],
				[duckDuckGo, () => new Response(page)],
			],
		});
		web.aiChanged(["openrouter"]);
		expect(await web.search("standard error")).toEqual([
			{ title: "SE", url: "https://stats.example/se", snippet: "" },
		]);
	});

	test("a saved key and choice survive a restart", async () => {
		const keychain = memoryKeychain();
		const settings = memorySettings();
		const { fetcher } = fakeFetch([[braveApi, braveAnswer]]);
		const first = await startWebSearch({
			keychain,
			settings,
			fetch: fetcher,
			apiKey: async () => undefined,
		});
		await first.execute({
			type: "set-search-key",
			engine: "brave",
			key: "good-brave",
		});
		const again = await startWebSearch({
			keychain,
			settings,
			fetch: fetcher,
			apiKey: async () => undefined,
		});
		expect(again.setup).toMatchObject({ chosen: "brave", using: "brave" });
		expect(again.setup.engines.find((e) => e.id === "brave")?.ready).toBe(true);
	});
});

test("DuckDuckGo results follow its redirect links and leave out ads", () => {
	const page = [
		`<a class="result__a" href="https://duckduckgo.com/y.js?ad_domain=shop.example&amp;u3=x">Buy stats</a>`,
		`<a class="result__a" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fen.wikipedia.org%2Fwiki%2FStandard_error&amp;rut=abc">Standard error - Wikipedia</a>`,
		`<a class="result__snippet" href="//duckduckgo.com/l/?uddg=https%3A%2F%2Fen.wikipedia.org%2Fwiki%2FStandard_error&amp;rut=abc">The <b>standard error</b> (SE)</a>`,
	].join("\n");
	expect(duckDuckGoHits(page)).toEqual([
		{
			title: "Standard error - Wikipedia",
			url: "https://en.wikipedia.org/wiki/Standard_error",
			snippet: "The standard error (SE)",
		},
	]);
});
