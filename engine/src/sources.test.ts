import { describe, expect, test } from "bun:test";
import { openSources, pageOf, quotes } from "./sources.ts";

/** Answers each address by the first matching pattern, and records what was asked. */
function fakeFetch(routes: [RegExp, string][]) {
  const asked: { url: string; agent: string | null }[] = [];
  const fetcher = (async (input: string | URL | Request, init?: RequestInit) => {
    const url = String(input);
    asked.push({ url, agent: new Headers(init?.headers).get("user-agent") });
    const body = routes.find(([pattern]) => pattern.test(url))?.[1];
    return body === undefined ? new Response("no", { status: 404 }) : new Response(body);
  }) as typeof fetch;
  return { fetcher, asked };
}

describe("quotes", () => {
  test("matches word for word, ignoring what PDFs and models change without changing words", () => {
    const text = "The standard error of the mean is σ/√n. Larger sam-\nples give “tighter” estimates.";
    expect(quotes(text, "larger samples give \"tighter\" estimates")).toBe(true);
    expect(quotes(text, "The  standard error\nof the mean")).toBe(true);
    expect(quotes(text, "Larger samples give tighter estimates")).toBe(false);
    expect(quotes(text, "mean")).toBe(false);
  });
});

test("a quote's page comes from the page marks before it", () => {
  const text = "[Page 2]\nIntro text here.\n\n[Page 3]\nThe standard error is sigma over root n.";
  expect(pageOf(text, "standard error is sigma")).toBe(3);
  expect(pageOf(text, "Intro text here")).toBe(2);
  expect(pageOf("No marks at all in this text.", "marks at all")).toBeUndefined();
});

describe("openSources", () => {
  test("searches Wikipedia in the asked language, naming the app and not the person", async () => {
    const { fetcher, asked } = fakeFetch([[/nl\.wikipedia\.org\/w\/api\.php.*list=search/, JSON.stringify({ query: { search: [{ title: "Standaardfout", snippet: 'De <span class="searchmatch">standaardfout</span> &amp; meer' }] } })]]);
    const hits = await openSources(fetcher).search("wikipedia", "standaardfout", "nl");
    expect(hits).toEqual([{ title: "Standaardfout", url: "https://nl.wikipedia.org/wiki/Standaardfout", snippet: "De standaardfout & meer" }]);
    expect(asked[0]!.agent).toBe("Flawlezz/0.1 (personal tutor app)");
  });

  test("reads a Wikipedia article as plain text, and an arXiv abstract", async () => {
    const { fetcher } = fakeFetch([
      [/prop=extracts/, JSON.stringify({ query: { pages: { "1": { title: "Standard error", extract: "The standard error is..." } } } })],
      [/id_list=2101\.00001/, "<feed><entry><id>http://arxiv.org/abs/2101.00001v2</id><title>On Means</title><summary> We study means. </summary></entry></feed>"],
    ]);
    const sources = openSources(fetcher);
    expect(await sources.read("https://en.wikipedia.org/wiki/Standard_error")).toEqual({ url: "https://en.wikipedia.org/wiki/Standard_error", site: "en.wikipedia.org", title: "Standard error", text: "The standard error is..." });
    expect(await sources.read("https://arxiv.org/abs/2101.00001v2")).toMatchObject({ site: "arxiv.org", title: "On Means", text: "On Means\n\nWe study means." });
  });

  test("reads nothing else", async () => {
    const { fetcher, asked } = fakeFetch([]);
    await expect(openSources(fetcher).read("https://example.com/page")).rejects.toThrow("Only Wikipedia articles and arXiv papers can be read.");
    expect(asked).toEqual([]);
  });
});
