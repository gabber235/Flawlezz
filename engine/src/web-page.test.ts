import { expect, test } from "bun:test";
import { isPublicAddress, readWebPage, withoutSiteName } from "./web-page.ts";

test("only addresses on the public internet count as public", () => {
	for (const address of ["93.184.216.34", "1.1.1.1", "2606:4700::1111"]) {
		expect(isPublicAddress(address)).toBe(true);
	}
	for (const address of [
		"127.0.0.1",
		"10.0.0.8",
		"172.20.1.1",
		"192.168.1.1",
		"169.254.169.254",
		"100.64.0.1",
		"0.0.0.0",
		"::1",
		"fd00::1",
		"fe80::1",
		"::ffff:192.168.1.1",
		"not an ip",
	]) {
		expect(isPublicAddress(address)).toBe(false);
	}
});

test("a redirect to a private address is not followed", async () => {
	const asked: string[] = [];
	const fetcher = (async (input: string | URL | Request) => {
		asked.push(String(input));
		return new Response(null, {
			status: 302,
			headers: { location: "http://192.168.1.1/admin" },
		});
	}) as typeof fetch;
	await expect(
		readWebPage("https://public.example/start", {
			fetch: fetcher,
			lookup: async () => ["93.184.216.34"],
		}),
	).rejects.toThrow("192.168.1.1 is not a public web address.");
	expect(asked).toEqual(["https://public.example/start"]);
});

test("a host that also answers with a private address is refused", async () => {
	const fetcher = (async () =>
		new Response("never")) as unknown as typeof fetch;
	await expect(
		readWebPage("https://both.example/", {
			fetch: fetcher,
			lookup: async () => ["93.184.216.34", "10.0.0.2"],
		}),
	).rejects.toThrow("not a public web address");
});

test("a page title loses the site name at its end, and only that", () => {
	expect(
		withoutSiteName(
			"Choosing Sample Size for a Reliable CLT Approximation \u2014 Clinical Biostats",
		),
	).toBe("Choosing Sample Size for a Reliable CLT Approximation");
	expect(
		withoutSiteName(
			"Thirty isn\u2019t the magic number \u2013 econometrics.blog",
		),
	).toBe("Thirty isn\u2019t the magic number");
	expect(withoutSiteName("Central Limit Theorem")).toBe(
		"Central Limit Theorem",
	);
	expect(withoutSiteName("Q&A - Stats")).toBe("Q&A - Stats");
});
