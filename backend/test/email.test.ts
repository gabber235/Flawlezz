// Sign in codes (convex/email.ts): codes reach the log only on a confirmed local deployment;
// a cloud, missing or malformed identity fails closed. Resend is faked: nothing is sent.
import { afterEach, describe, expect, mock, spyOn, test } from "bun:test";
import { isLocalDeployment, sendCode } from "../convex/email.ts";

const local = {
	CONVEX_CLOUD_URL: "http://127.0.0.1:3210",
	CONVEX_SITE_URL: "http://127.0.0.1:3211",
};
const cloud = {
	CONVEX_CLOUD_URL: "https://moonlit-swan-742.eu-west-1.convex.cloud",
	CONVEX_SITE_URL: "https://moonlit-swan-742.eu-west-1.convex.site",
};

const realFetch = globalThis.fetch;
afterEach(() => {
	globalThis.fetch = realFetch;
	mock.restore();
});

/** Runs sendCode with no network, and returns what it logged and fetched. */
async function send(env: Record<string, string | undefined>) {
	const log = spyOn(console, "log").mockImplementation(() => undefined);
	const fetched: string[] = [];
	const bodies: string[] = [];
	globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
		fetched.push(String(input));
		bodies.push(String(init?.body));
		return new Response("{}", { status: 200 });
	}) as typeof fetch;
	const outcome = await sendCode("learner@example.test", "123456", env).then(
		() => "sent",
		(e: Error) => e.message,
	);
	return { outcome, logged: log.mock.calls.flat().join("\n"), fetched, bodies };
}

describe("isLocalDeployment", () => {
	test("only loopback http for both URLs", () => {
		expect(isLocalDeployment(local)).toBe(true);
		expect(
			isLocalDeployment({
				CONVEX_CLOUD_URL: "http://localhost:3210",
				CONVEX_SITE_URL: "http://[::1]:3211",
			}),
		).toBe(true);
	});

	for (const [name, env] of Object.entries({
		cloud,
		"no identity": {},
		"only one URL": { CONVEX_CLOUD_URL: local.CONVEX_CLOUD_URL },
		malformed: { CONVEX_CLOUD_URL: "not a url", CONVEX_SITE_URL: "127.0.0.1" },
		"https on loopback": {
			CONVEX_CLOUD_URL: "https://127.0.0.1:3210",
			CONVEX_SITE_URL: "https://127.0.0.1:3211",
		},
		"loopback look-alike": {
			CONVEX_CLOUD_URL: "http://127.0.0.1.evil.test",
			CONVEX_SITE_URL: "http://localhost.evil.test",
		},
		"local site, cloud API": {
			CONVEX_CLOUD_URL: cloud.CONVEX_CLOUD_URL,
			CONVEX_SITE_URL: local.CONVEX_SITE_URL,
		},
	})) {
		test(`not local: ${name}`, () => {
			expect(isLocalDeployment(env)).toBe(false);
		});
	}
});

describe("sendCode", () => {
	test("logs the code on a local deployment with AUTH_LOG_CODES=1", async () => {
		const { outcome, logged, fetched } = await send({
			...local,
			AUTH_LOG_CODES: "1",
		});
		expect(outcome).toBe("sent");
		expect(logged).toContain("sign in code for learner@example.test: 123456");
		expect(fetched).toEqual([]);
	});

	for (const [name, identity] of Object.entries({
		cloud,
		"no identity": {},
		malformed: { CONVEX_CLOUD_URL: "::", CONVEX_SITE_URL: "::" },
	})) {
		test(`never logs a code with AUTH_LOG_CODES=1 on ${name}`, async () => {
			const { outcome, logged, fetched } = await send({
				...identity,
				AUTH_LOG_CODES: "1",
			});
			expect(outcome).toMatch(/only on a local deployment/);
			expect(logged).not.toContain("123456");
			expect(fetched).toEqual([]);
		});
	}

	test("logs nothing locally unless AUTH_LOG_CODES is exactly 1", async () => {
		for (const value of [undefined, "", "true", "0"]) {
			const { outcome, logged } = await send({
				...local,
				AUTH_LOG_CODES: value,
			});
			expect(outcome).toMatch(/No email sender/);
			expect(logged).not.toContain("123456");
		}
	});

	test("sends through Resend when it is set, on the cloud too, without logging", async () => {
		const { outcome, logged, fetched } = await send({
			...cloud,
			AUTH_LOG_CODES: "1",
			RESEND_API_KEY: "re_fake",
			AUTH_EMAIL_FROM: "Flawlezz <codes@example.test>",
		});
		expect(outcome).toBe("sent");
		expect(fetched).toEqual(["https://api.resend.com/emails"]);
		expect(logged).not.toContain("123456");
	});

	test("the email shows the code as text and carries the picture it shows", async () => {
		const { bodies } = await send({
			...cloud,
			RESEND_API_KEY: "re_fake",
			AUTH_EMAIL_FROM: "Flawlezz <codes@example.test>",
		});
		const email = JSON.parse(bodies[0] ?? "");
		expect(email.to).toBe("learner@example.test");
		expect(email.subject).toStartWith("123456");
		expect(email.text).toContain("123456");
		expect(email.html).toContain(">123456<");
		const shown = [...email.html.matchAll(/src="([^"]+)"/g)].map((m) => m[1]);
		expect(shown).toEqual(
			email.attachments.map(
				(a: { content_id: string }) => `cid:${a.content_id}`,
			),
		);
		const jpeg = Buffer.from(email.attachments[0].content, "base64");
		expect(jpeg.subarray(0, 3).toString("hex")).toBe("ffd8ff");
	});
});
