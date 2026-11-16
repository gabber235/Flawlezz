/**
 * Reads a page from the open web as plain text, for the tutor to teach from and quote.
 * The address comes from a model, so only public addresses are fetched: never this Mac,
 * the home network, or other private ranges, also not by redirect.
 */
import { lookup as dnsLookup } from "node:dns/promises";
import { isIP } from "node:net";
import { SourceProblem, type Page } from "./page.ts";

const systemLookup: Lookup = async (host) =>
	(await dnsLookup(host, { all: true })).map((a) => a.address);
const maxRedirects = 5;
const maxBytes = 3 * 1024 * 1024;
const pageChars = 20_000;
const mappedIpv4 = /^::ffff:(\d+\.\d+\.\d+\.\d+)$/;
const uniqueLocal = /^f[cd]/;
const linkLocal = /^fe[89ab]/;
const wwwPrefix = /^www\./;
const titleSeparator = /\s+[|\u2013\u2014-]\s+/;

/** Refuses addresses that are not plain web pages on public hosts. */
async function checkAddress(url: URL, lookup: Lookup): Promise<void> {
	if (url.protocol !== "https:" && url.protocol !== "http:") {
		throw new SourceProblem("Only web pages (http or https) can be read.");
	}
	if (url.port && url.port !== "80" && url.port !== "443") {
		throw new SourceProblem("Only web pages on the usual ports can be read.");
	}
	if (url.username || url.password) {
		throw new SourceProblem("Addresses with a name and password are not read.");
	}
	const host = url.hostname.replace(/^\[|\]$/g, "");
	const addresses = isIP(host)
		? [host]
		: await lookup(host).catch(() => {
				throw new SourceProblem(`${host} could not be found.`);
			});
	// Every address must be public: a host that also answers with a private one could be steered at the home network.
	if (addresses.length === 0 || !addresses.every(isPublicAddress)) {
		throw new SourceProblem(`${host} is not a public web address.`);
	}
}

/** The address as a URL, or the problem the tutor can read. */
function parseAddress(address: string): URL {
	try {
		return new URL(address);
	} catch (error) {
		throw new SourceProblem(`"${address}" is not a web address.`, {
			cause: error,
		});
	}
}

/** Where a redirect response points, or undefined when it is not a redirect. */
function redirectLocation(response: Response): string | undefined {
	const next = response.headers.get("location");
	return response.status >= 300 && response.status < 400 && next
		? next
		: undefined;
}

/** The page a successful response holds: its title and readable text, or why it cannot be read. */
async function pageFrom(response: Response, url: URL): Promise<Page> {
	if (!response.ok) {
		throw new SourceProblem(`${url.host} answered ${response.status}`);
	}
	const type = response.headers.get("content-type") ?? "";
	if (type.includes("pdf")) {
		throw new SourceProblem(
			"That is a PDF. PDFs from the web can not be read yet; the learner can drop it into the chat.",
		);
	}
	if (!(type.includes("html") || type.includes("text/plain"))) {
		throw new SourceProblem(
			`That is not a web page (${type.split(";")[0] || "unknown type"}).`,
		);
	}
	const raw = await limitedText(response);
	const { title, text } = type.includes("html")
		? await pageText(raw)
		: { title: url.pathname.split("/").pop() || url.host, text: raw };
	if (text.trim().length < 200) {
		throw new SourceProblem(
			"The page has almost no readable text; it may need a browser to show it.",
		);
	}
	return {
		url: url.href,
		site: url.hostname.replace(wwwPrefix, ""),
		title: withoutSiteName(title) || url.host,
		text: text.slice(0, pageChars),
	};
}

/** The body as text, cut at `maxBytes` so a huge page cannot fill memory. */
async function limitedText(response: Response): Promise<string> {
	const reader = response.body?.getReader();
	if (!reader) {
		return "";
	}
	const chunks: Uint8Array[] = [];
	let size = 0;
	while (size < maxBytes) {
		// biome-ignore lint/performance/noAwaitInLoops: a stream gives its chunks one after another.
		const { done, value } = await reader.read();
		if (done) {
			break;
		}
		chunks.push(value);
		size += value.byteLength;
	}
	await reader.cancel().catch(() => {
		// The text read so far is kept; a body that will not cancel changes nothing about it.
	});
	return new TextDecoder().decode(Buffer.concat(chunks).subarray(0, maxBytes));
}

/** Elements whose text is never the page's content. */
const skipped =
	"script, style, noscript, template, svg, canvas, iframe, nav, header, footer, aside, form, button, select, dialog";

/** Elements that start a new line. */
const blocks = new Set([
	"p",
	"div",
	"section",
	"article",
	"main",
	"li",
	"ul",
	"ol",
	"br",
	"tr",
	"table",
	"blockquote",
	"pre",
	"h1",
	"h2",
	"h3",
	"h4",
	"h5",
	"h6",
	"dd",
	"dt",
	"figcaption",
	"hr",
]);

const named: Readonly<Record<string, string>> = {
	amp: "&",
	lt: "<",
	gt: ">",
	quot: '"',
	apos: "'",
	nbsp: " ",
	mdash: "—",
	ndash: "–",
	hellip: "…",
	lsquo: "‘",
	rsquo: "’",
	ldquo: "“",
	rdquo: "”",
	times: "×",
	minus: "−",
	middot: "·",
	deg: "°",
	plusmn: "±",
	sigma: "σ",
	mu: "μ",
};

function decodeEntities(text: string): string {
	return text.replace(
		/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi,
		(whole, code: string) => {
			if (code[0] === "#") {
				const point =
					code[1] === "x" || code[1] === "X"
						? Number.parseInt(code.slice(2), 16)
						: Number.parseInt(code.slice(1), 10);
				return Number.isFinite(point) && point > 0 && point <= 0x10_ff_ff
					? String.fromCodePoint(point)
					: whole;
			}
			return named[code.toLowerCase()] ?? whole;
		},
	);
}

export type Lookup = (host: string) => Promise<readonly string[]>;

/** Whether an IP address is on the public internet, as opposed to loopback, private, link local and the like. */
export function isPublicAddress(address: string): boolean {
	const version = isIP(address);
	if (version === 4) {
		const [a, b] = address.split(".").map(Number) as [number, number];
		return !(
			a === 0 ||
			a === 10 ||
			a === 127 ||
			(a === 100 && b >= 64 && b <= 127) ||
			(a === 169 && b === 254) ||
			(a === 172 && b >= 16 && b <= 31) ||
			(a === 192 && b === 168) ||
			(a === 198 && (b === 18 || b === 19)) ||
			a >= 224
		);
	}
	if (version === 6) {
		const lower = address.toLowerCase();
		const [, ipv4] = lower.match(mappedIpv4) ?? [];
		if (ipv4 !== undefined) {
			return isPublicAddress(ipv4);
		}
		return !(
			lower === "::" ||
			lower === "::1" ||
			uniqueLocal.test(lower) ||
			linkLocal.test(lower) ||
			lower.startsWith("ff")
		);
	}
	return false;
}

/** Reads `address`, following redirects to public addresses only. Throws a `SourceProblem` the tutor can read. */
export async function readWebPage(
	address: string,
	{
		fetch: fetcher = fetch,
		lookup = systemLookup,
	}: { fetch?: typeof fetch; lookup?: Lookup } = {},
): Promise<Page> {
	let url = parseAddress(address);
	for (let hop = 0; ; hop++) {
		// biome-ignore lint/performance/noAwaitInLoops: each hop follows the redirect the one before it answered with.
		await checkAddress(url, lookup);
		const response = await fetcher(url, {
			redirect: "manual",
			headers: {
				accept: "text/html, text/plain;q=0.9",
				"user-agent":
					"Mozilla/5.0 (compatible; Flawlezz/0.1; personal tutor app)",
			},
			signal: AbortSignal.timeout(15_000),
		});
		const next = redirectLocation(response);
		if (next === undefined) {
			return pageFrom(response, url);
		}
		if (hop >= maxRedirects) {
			throw new SourceProblem("The page redirects too often.");
		}
		url = new URL(next, url);
	}
}

/** A page title without the site name pages add at the end ("Sample size – Some Blog"): the card names the site already. */
export function withoutSiteName(title: string): string {
	const parts = title.split(titleSeparator);
	const last = parts.at(-1) ?? "";
	return parts.length > 1 &&
		last.length <= 40 &&
		title.length - last.length >= 12
		? parts.slice(0, -1).join(" - ")
		: title;
}

/**
 * The readable text of an HTML page: the article or main part when it has one, else the body,
 * without menus, scripts and forms. Line breaks follow the page's blocks.
 */
export async function pageText(
	html: string,
): Promise<{ title: string; text: string }> {
	let title = "";
	let skipDepth = 0;
	let inTitle = false;
	let mainDepth = 0;
	const all: string[] = [];
	const main: string[] = [];
	const write = (piece: string) => {
		all.push(piece);
		if (mainDepth > 0) {
			main.push(piece);
		}
	};
	const rewriter = new HTMLRewriter()
		.on("title", {
			element(el) {
				inTitle = true;
				el.onEndTag(() => {
					inTitle = false;
				});
			},
			text(chunk) {
				if (inTitle) {
					title += chunk.text;
				}
			},
		})
		.on(skipped, {
			element(el) {
				if (!el.canHaveContent || el.selfClosing) {
					return;
				}
				skipDepth++;
				el.onEndTag(() => {
					skipDepth--;
				});
			},
		})
		.on("article, main, [role=main]", {
			element(el) {
				if (!el.canHaveContent || el.selfClosing) {
					return;
				}
				mainDepth++;
				el.onEndTag(() => {
					mainDepth--;
				});
			},
		})
		.on("*", {
			element(el) {
				if (!blocks.has(el.tagName)) {
					return;
				}
				if (skipDepth === 0) {
					write("\n");
				}
				if (el.canHaveContent && !el.selfClosing) {
					el.onEndTag(() => {
						if (skipDepth === 0) {
							write("\n");
						}
					});
				}
			},
		})
		.on("body", {
			text(chunk) {
				if (skipDepth === 0 && !inTitle) {
					write(chunk.text);
				}
			},
		});
	await rewriter.transform(new Response(html)).text();
	const tidy = (pieces: string[]) =>
		decodeEntities(pieces.join(""))
			.split("\n")
			.map((line) => line.replace(/[ \t ]+/g, " ").trim())
			.filter((line, i, lines) => line !== "" || (i > 0 && lines[i - 1] !== ""))
			.join("\n")
			.trim();
	const mainText = tidy(main);
	return {
		title: decodeEntities(title).replace(/\s+/g, " ").trim(),
		text: mainText.length >= 500 ? mainText : tidy(all),
	};
}
