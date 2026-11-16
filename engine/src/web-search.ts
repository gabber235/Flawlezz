/**
 * Searching the whole web, by whichever engine the learner set up: one with its own key
 * (Brave, Tavily, Exa), OpenRouter on the tutor's own key, or DuckDuckGo's public page from
 * this Mac, which needs nothing. Wikipedia and arXiv are searched without any of these.
 */
import {
	searchEngineIds,
	type Command,
	type CommandResult,
	type SearchEngineId,
	type SearchEngineOption,
	type SearchSetup,
} from "@flawlezz/protocol";
import { refuse } from "./refusal.ts";
import type { Keychain } from "./credentials.ts";
import type { SettingsStore } from "./settings.ts";
import { SourceProblem } from "./page.ts";
import type { SearchHit } from "./sources.ts";

/** A key the engine refused: wrong, revoked, or out of credit. */
class KeyRejected extends SourceProblem {}

const results = 6;
const timeout = () => AbortSignal.timeout(15_000);

/** The response when it holds results; throws the problem the tutor can read when it does not. */
function answer(response: Response, engine: string): Response {
	if (response.status === 401 || response.status === 403) {
		throw new KeyRejected(`${engine} refused the key (${response.status})`);
	}
	if (response.status === 402) {
		throw new SourceProblem(`${engine} is out of credit (402)`);
	}
	if (response.status === 429) {
		throw new SourceProblem(
			`${engine} is busy or at its limit right now (429)`,
		);
	}
	if (!response.ok) {
		throw new SourceProblem(`${engine} answered ${response.status}`);
	}
	return response;
}

interface Engine {
	readonly name: string;
	readonly needs: SearchEngineOption["needs"];
	readonly note: string;
	readonly keyUrl?: string;
	search: (
		query: string,
		key: string,
		fetcher: typeof fetch,
	) => Promise<SearchHit[]>;
}

const engines: Readonly<Record<SearchEngineId, Engine>> = {
	brave: {
		name: "Brave Search",
		needs: "key",
		note: "1,000 searches a month free, then $5 per 1,000.",
		keyUrl: "https://api-dashboard.search.brave.com/app/keys",
		async search(query, key, fetcher) {
			const url = `https://api.search.brave.com/res/v1/web/search?count=${results}&q=${encodeURIComponent(query)}`;
			const response = answer(
				await fetcher(url, {
					headers: { accept: "application/json", "x-subscription-token": key },
					signal: timeout(),
				}),
				"Brave Search",
			);
			const data = (await response.json()) as {
				web?: {
					results?: { title: string; url: string; description?: string }[];
				};
			};
			return (data.web?.results ?? []).map((hit) => ({
				title: plain(hit.title),
				url: hit.url,
				snippet: plain(hit.description ?? ""),
			}));
		},
	},
	tavily: {
		name: "Tavily",
		needs: "key",
		note: "Made for AI. 1,000 searches a month free.",
		keyUrl: "https://app.tavily.com/home",
		async search(query, key, fetcher) {
			const response = answer(
				await fetcher("https://api.tavily.com/search", {
					method: "POST",
					headers: {
						authorization: `Bearer ${key}`,
						"content-type": "application/json",
					},
					// biome-ignore lint/style/useNamingConvention: Tavily's request field.
					body: JSON.stringify({ query, max_results: results }),
					signal: timeout(),
				}),
				"Tavily",
			);
			const data = (await response.json()) as {
				results?: { title: string; url: string; content?: string }[];
			};
			return (data.results ?? []).map((hit) => ({
				title: hit.title,
				url: hit.url,
				snippet: (hit.content ?? "").slice(0, 400),
			}));
		},
	},
	exa: {
		name: "Exa",
		needs: "key",
		note: "Finds pages by meaning. Free credit, then about $7 per 1,000.",
		keyUrl: "https://dashboard.exa.ai/api-keys",
		async search(query, key, fetcher) {
			const response = answer(
				await fetcher("https://api.exa.ai/search", {
					method: "POST",
					headers: { "x-api-key": key, "content-type": "application/json" },
					body: JSON.stringify({
						query,
						numResults: results,
						contents: { highlights: true },
					}),
					signal: timeout(),
				}),
				"Exa",
			);
			const data = (await response.json()) as {
				results?: {
					title?: string;
					url: string;
					highlights?: string[];
					text?: string;
				}[];
			};
			return (data.results ?? []).map((hit) => ({
				title: hit.title ?? hit.url,
				url: hit.url,
				snippet: (hit.highlights?.join(" … ") ?? hit.text ?? "").slice(0, 400),
			}));
		},
	},
	openrouter: {
		name: "OpenRouter",
		needs: "openrouter",
		note: "Uses your OpenRouter account. Under a cent a search.",
		// OpenRouter has no plain search call; its web plugin searches before a tiny model answers, and the results come back as citations.
		async search(query, key, fetcher) {
			// Spare models, in case one is rate limited upstream for a moment.
			const body = {
				models: [
					"google/gemini-2.5-flash-lite",
					"openai/gpt-5-nano",
					"google/gemini-2.5-flash",
				],
				// biome-ignore lint/style/useNamingConvention: OpenRouter's request field.
				max_tokens: 16,
				messages: [{ role: "user", content: query }],
				// biome-ignore lint/style/useNamingConvention: OpenRouter's plugin field.
				plugins: [{ id: "web", engine: "exa", max_results: results }],
			};
			const response = answer(
				await fetcher("https://openrouter.ai/api/v1/chat/completions", {
					method: "POST",
					headers: {
						authorization: `Bearer ${key}`,
						"content-type": "application/json",
					},
					body: JSON.stringify(body),
					signal: timeout(),
				}),
				"OpenRouter",
			);
			const data = (await response.json()) as {
				choices?: {
					message?: {
						annotations?: {
							type: string;
							// biome-ignore lint/style/useNamingConvention: OpenRouter's response field.
							url_citation?: { url: string; title?: string; content?: string };
						}[];
					};
				}[];
			};
			return (data.choices?.[0]?.message?.annotations ?? []).flatMap((a) =>
				a.type === "url_citation" && a.url_citation
					? [
							{
								title: a.url_citation.title ?? a.url_citation.url,
								url: a.url_citation.url,
								snippet: (a.url_citation.content ?? "")
									.replace(/\s+/g, " ")
									.slice(0, 400),
							},
						]
					: [],
			);
		},
	},
	duckduckgo: {
		name: "DuckDuckGo",
		needs: "nothing",
		note: "Free, nothing to set up. Can stop working if DuckDuckGo blocks it.",
		async search(query, _key, fetcher) {
			const response = answer(
				await fetcher("https://html.duckduckgo.com/html/", {
					method: "POST",
					headers: {
						"content-type": "application/x-www-form-urlencoded",
						"user-agent":
							"Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
					},
					body: new URLSearchParams({ q: query }),
					signal: timeout(),
				}),
				"DuckDuckGo",
			);
			const hits = duckDuckGoHits(await response.text());
			if (hits.length === 0) {
				throw new SourceProblem(
					"DuckDuckGo gave no results page; it may be blocking searches from here for a while",
				);
			}
			return hits.slice(0, results);
		},
	},
};

const webAddress = /^https?:\/\//;

/** DuckDuckGo sometimes links through its own redirect; ads go through its ad click address. */
function resultUrl(href: string): string | undefined {
	const absolute = href.startsWith("//") ? `https:${href}` : href;
	let url: URL;
	try {
		url = new URL(absolute);
	} catch {
		return undefined;
	}
	if (url.hostname.endsWith("duckduckgo.com")) {
		const target = url.searchParams.get("uddg");
		return target && webAddress.test(target) ? target : undefined;
	}
	return url.protocol === "https:" || url.protocol === "http:"
		? url.href
		: undefined;
}

function plain(html: string): string {
	return html
		.replace(/<[^>]+>/g, "")
		.replace(/&quot;/g, '"')
		.replace(/&#x27;|&#0?39;/g, "'")
		.replace(/&lt;/g, "<")
		.replace(/&gt;/g, ">")
		.replace(/&nbsp;/g, " ")
		.replace(/&amp;/g, "&")
		.replace(/\s+/g, " ")
		.trim();
}

const keyed = searchEngineIds.filter((id) => engines[id].needs === "key");

export type SearchCommand = Extract<
	Command,
	{ type: "choose-search" | "set-search-key" | "forget-search-key" }
>;
export type SearchListener = (setup: SearchSetup) => void;

export interface WebSearch {
	readonly setup: SearchSetup;
	/** Calls `listener` with the current setup, then after every change. Returns the unsubscribe function. */
	subscribe: (listener: SearchListener) => () => void;
	execute: (command: SearchCommand) => Promise<CommandResult>;
	/** Searches with the engine in use. Throws a `SourceProblem` the tutor can read. */
	search: (query: string) => Promise<readonly SearchHit[]>;
	/** Tells which AI providers are connected now; OpenRouter can search while it is one of them. */
	aiChanged: (connected: readonly string[]) => void;
}

export interface WebSearchOptions {
	readonly keychain: Keychain;
	readonly settings: SettingsStore;
	/** A connected provider's key, for OpenRouter's search. */
	readonly apiKey: (provider: string) => Promise<string | undefined>;
	readonly fetch?: typeof fetch;
	readonly service?: string;
}

/** The results on DuckDuckGo's plain HTML page, without ads. */
export function duckDuckGoHits(html: string): SearchHit[] {
	const titles = [
		...html.matchAll(
			/<a[^>]*class="result__a"[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g,
		),
	];
	const snippets = [
		...html.matchAll(
			/<a[^>]*class="result__snippet"[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/a>/g,
		),
	];
	return titles.flatMap(([, href = "", title = ""]) => {
		const url = resultUrl(plain(href));
		if (!url) {
			return [];
		}
		const snippet =
			snippets.find(([, other = ""]) => resultUrl(plain(other)) === url)?.[2] ??
			"";
		return [{ title: plain(title), url, snippet: plain(snippet) }];
	});
}

/** Keeps the choice in settings and each key in the keychain, never in memory longer than a search. */
export async function startWebSearch({
	keychain,
	settings,
	apiKey,
	fetch: fetcher = fetch,
	service = "app.flawlezz",
}: WebSearchOptions): Promise<WebSearch> {
	const entry = (id: SearchEngineId) => ({ service, name: `search-${id}` });
	const listeners = new Set<SearchListener>();
	const saved = new Set<SearchEngineId>();
	for (const id of keyed) {
		// biome-ignore lint/performance/noAwaitInLoops: the keychain is asked one entry at a time, so the Mac shows at most one access prompt at once.
		if (await keychain.get(entry(id)).catch(() => null)) {
			saved.add(id);
		}
	}
	let chosen = (await settings.read()).search?.chosen ?? "auto";
	let onOpenRouter = false;
	let checking: SearchEngineId | undefined;
	let problem: string | undefined;

	const ready = (id: SearchEngineId) => {
		const { needs } = engines[id];
		if (needs === "key") {
			return saved.has(id);
		}
		return needs === "openrouter" ? onOpenRouter : true;
	};
	// A choice that stopped being ready (its key forgotten, OpenRouter disconnected) falls back to auto rather than failing every search.
	const using = (): SearchEngineId =>
		chosen !== "auto" && ready(chosen)
			? chosen
			: (searchEngineIds.find(ready) ?? "duckduckgo");
	const state = (): SearchSetup => ({
		chosen,
		using: using(),
		engines: searchEngineIds.map((id) => {
			const { name, needs, note, keyUrl } = engines[id];
			return {
				id,
				name,
				needs,
				ready: ready(id),
				note,
				...(keyUrl ? { keyUrl } : {}),
			};
		}),
		...(checking ? { checking } : {}),
		...(problem ? { problem } : {}),
	});
	const publish = () => {
		const setup = state();
		for (const listener of listeners) {
			listener(setup);
		}
	};
	const choose = async (next: "auto" | SearchEngineId) => {
		chosen = next;
		await settings.write({
			...(await settings.read()),
			search: { chosen: next },
		});
	};

	async function keyFor(id: SearchEngineId): Promise<string> {
		switch (engines[id].needs) {
			case "key": {
				const key = await keychain.get(entry(id));
				if (!key) {
					throw new SourceProblem(`${engines[id].name} has no key saved`);
				}
				return key;
			}
			case "openrouter": {
				const key = await apiKey("openrouter");
				if (!key) {
					throw new SourceProblem(
						"OpenRouter search needs OpenRouter connected with a key",
					);
				}
				return key;
			}
			case "nothing":
				return "";
		}
	}

	async function chooseSearch(
		command: Extract<SearchCommand, { type: "choose-search" }>,
	): Promise<CommandResult> {
		if (command.engine !== "auto" && !ready(command.engine)) {
			return refuse(
				"search-not-ready",
				`${engines[command.engine].name} needs ${engines[command.engine].needs === "key" ? "a key" : "the tutor on OpenRouter"} first`,
			);
		}
		problem = undefined;
		await choose(command.engine);
		publish();
		return { ok: true };
	}

	/** Why a key failed its check, in words for the learner. */
	function keyProblem(name: string, error: unknown): string {
		if (error instanceof KeyRejected) {
			return `${name} did not accept that key. Copy it again from its site.`;
		}
		return `Could not check the key: ${error instanceof Error ? error.message : String(error)}. Try again in a moment.`;
	}

	async function setSearchKey(
		command: Extract<SearchCommand, { type: "set-search-key" }>,
	): Promise<CommandResult> {
		const engine = engines[command.engine];
		if (engine.needs !== "key") {
			return refuse("invalid-command", `${engine.name} takes no key`);
		}
		if (checking) {
			return refuse("busy", "a key is being checked");
		}
		checking = command.engine;
		problem = undefined;
		publish();
		const key = command.key.trim();
		try {
			await engine.search("Wikipedia", key, fetcher);
		} catch (error) {
			checking = undefined;
			problem = keyProblem(engine.name, error);
			publish();
			return refuse("key-rejected", problem);
		}
		await keychain.set({ ...entry(command.engine), value: key });
		saved.add(command.engine);
		checking = undefined;
		await choose(command.engine);
		publish();
		return { ok: true };
	}

	async function forgetSearchKey(
		command: Extract<SearchCommand, { type: "forget-search-key" }>,
	): Promise<CommandResult> {
		await keychain.delete(entry(command.engine));
		saved.delete(command.engine);
		if (chosen === command.engine) {
			await choose("auto");
		}
		publish();
		return { ok: true };
	}

	function execute(command: SearchCommand): Promise<CommandResult> {
		switch (command.type) {
			case "choose-search":
				return chooseSearch(command);
			case "set-search-key":
				return setSearchKey(command);
			case "forget-search-key":
				return forgetSearchKey(command);
		}
	}

	return {
		get setup() {
			return state();
		},
		subscribe(listener) {
			listeners.add(listener);
			listener(state());
			return () => listeners.delete(listener);
		},
		aiChanged(connected) {
			if (onOpenRouter === connected.includes("openrouter")) {
				return;
			}
			onOpenRouter = connected.includes("openrouter");
			publish();
		},
		async search(query) {
			// The engine in use first; when it fails, the other ready ones in order, so one busy service does not stop the tutor.
			const order = [
				using(),
				...searchEngineIds.filter((id) => ready(id) && id !== using()),
			];
			let first: unknown;
			for (const id of order) {
				try {
					// biome-ignore lint/performance/noAwaitInLoops: a fallback: the next engine is asked only when this one fails.
					return await engines[id].search(query, await keyFor(id), fetcher);
				} catch (error) {
					first ??= error;
				}
			}
			throw first;
		},
		execute,
	};
}
