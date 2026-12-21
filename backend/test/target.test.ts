// The dev scripts' guard (scripts/target.ts): they reach a local or cloud dev deployment,
// pin the CLI to it, and refuse anything else before running a Convex command.
import { describe, expect, test } from "bun:test";
import {
	cliEnvironment,
	emailSender,
	resolveTarget,
} from "../scripts/target.ts";

const eu = {
	CONVEX_DEPLOYMENT: "dev:moonlit-swan-742",
	CONVEX_URL: "https://moonlit-swan-742.eu-west-1.convex.cloud",
	CONVEX_SITE_URL: "https://moonlit-swan-742.eu-west-1.convex.site",
};
const anonymous = {
	CONVEX_DEPLOYMENT: "anonymous:anonymous-agent",
	CONVEX_URL: "http://127.0.0.1:3210",
	CONVEX_SITE_URL: "http://127.0.0.1:3211",
};
const devKey = "dev:calm-fox-123|secret";

describe("deploy key", () => {
	test("reaches its deployment on the default region's URLs", () => {
		expect(resolveTarget({ CONVEX_DEPLOY_KEY: devKey }, {})).toMatchObject({
			kind: "cloud",
			name: "calm-fox-123",
			url: "https://calm-fox-123.convex.cloud",
			site: "https://calm-fox-123.convex.site",
			cliEnv: { CONVEX_DEPLOY_KEY: devKey },
			cliArgs: [],
		});
	});

	for (const key of [
		"prod:calm-fox-123|s",
		"preview:calm-fox-123|s",
		"project:t:p|s",
		"s",
	]) {
		test(`refuses ${key.split("|")[0]}`, () => {
			expect(() => resolveTarget({ CONVEX_DEPLOY_KEY: key }, eu)).toThrow(
				/only run on a local or dev deployment/,
			);
		});
	}

	test("ignores .env.local URLs of another deployment, even as Bun loaded them", () => {
		// Bun copies .env.local into the environment, so the same values show up in both.
		const target = resolveTarget({ CONVEX_DEPLOY_KEY: devKey, ...eu }, eu);
		expect(target.url).toBe("https://calm-fox-123.convex.cloud");
		expect(target.site).toBe("https://calm-fox-123.convex.site");
	});

	test("takes .env.local URLs of its own deployment, with the region", () => {
		const key = "dev:moonlit-swan-742|secret";
		expect(resolveTarget({ CONVEX_DEPLOY_KEY: key }, eu)).toMatchObject({
			url: eu.CONVEX_URL,
			site: eu.CONVEX_SITE_URL,
		});
	});

	test("takes explicit regional URLs that match it", () => {
		const target = resolveTarget(
			{
				CONVEX_DEPLOY_KEY: devKey,
				CONVEX_URL: "https://calm-fox-123.eu-west-1.convex.cloud",
				CONVEX_SITE_URL: "https://calm-fox-123.eu-west-1.convex.site",
			},
			anonymous,
		);
		expect(target.site).toBe("https://calm-fox-123.eu-west-1.convex.site");
	});

	test("refuses explicit URLs of another deployment or another region", () => {
		for (const [url, site] of [
			["https://other-cat-1.convex.cloud", "https://calm-fox-123.convex.site"],
			[
				"https://calm-fox-123.eu-west-1.convex.cloud",
				"https://calm-fox-123.convex.site",
			],
			[
				"https://calm-fox-123.convex.cloud.evil.test",
				"https://calm-fox-123.convex.site",
			],
			["http://calm-fox-123.convex.cloud", "https://calm-fox-123.convex.site"],
		]) {
			expect(() =>
				resolveTarget(
					{ CONVEX_DEPLOY_KEY: devKey, CONVEX_URL: url, CONVEX_SITE_URL: site },
					{},
				),
			).toThrow(/are not the URLs of calm-fox-123/);
		}
	});
});

describe(".env.local", () => {
	test("a local deployment is pinned by the anonymous agent mode", () => {
		expect(resolveTarget({}, anonymous)).toMatchObject({
			kind: "local",
			cliEnv: { CONVEX_AGENT_MODE: "anonymous" },
			cliArgs: [],
		});
	});

	test("a local deployment must answer on loopback", () => {
		expect(() =>
			resolveTarget(
				{},
				{ ...anonymous, CONVEX_SITE_URL: "http://10.0.0.5:3211" },
			),
		).toThrow(/must answer on this machine/);
		expect(() =>
			resolveTarget(
				{},
				{ ...anonymous, CONVEX_URL: "https://moonlit-swan-742.convex.cloud" },
			),
		).toThrow(/must answer on this machine/);
	});

	test("a cloud dev deployment is pinned by --deployment, regional URLs included", () => {
		expect(resolveTarget({}, eu)).toMatchObject({
			kind: "cloud",
			name: "moonlit-swan-742",
			url: eu.CONVEX_URL,
			site: eu.CONVEX_SITE_URL,
			cliEnv: {},
			cliArgs: ["--deployment", "moonlit-swan-742"],
		});
	});

	test("a cloud deployment's URLs must be its own", () => {
		expect(() =>
			resolveTarget(
				{},
				{ ...eu, CONVEX_SITE_URL: "https://other-cat-1.eu-west-1.convex.site" },
			),
		).toThrow(/are not the URLs of moonlit-swan-742/);
	});

	test("refuses a production deployment", () => {
		expect(() =>
			resolveTarget({}, { ...eu, CONVEX_DEPLOYMENT: "prod:moonlit-swan-742" }),
		).toThrow(/only run on a local or dev deployment/);
	});

	test("refuses a self-hosted setting the CLI would follow", () => {
		expect(() =>
			resolveTarget(
				{},
				{ ...anonymous, CONVEX_SELF_HOSTED_URL: "https://x.test" },
			),
		).toThrow(/CONVEX_SELF_HOSTED_URL/);
	});

	test("asks for a deployment when none is configured", () => {
		expect(() => resolveTarget({}, {})).toThrow(/No deployment configured/);
	});
});

describe("CLI environment", () => {
	test("drops every ambient selection variable, keeps the target's", () => {
		const ambient = {
			PATH: "/bin",
			CONVEX_DEPLOYMENT: "prod:other-cat-1",
			CONVEX_DEPLOY_KEY: "prod:other-cat-1|s",
			CONVEX_SELF_HOSTED_URL: "https://x.test",
			CONVEX_SELF_HOSTED_ADMIN_KEY: "k",
			CONVEX_URL: "https://other-cat-1.convex.cloud",
			CONVEX_AGENT_MODE: "anonymous",
		};
		expect(cliEnvironment(ambient, resolveTarget({}, eu))).toEqual({
			PATH: "/bin",
		});
		expect(
			cliEnvironment(ambient, resolveTarget({ CONVEX_DEPLOY_KEY: devKey }, {})),
		).toEqual({ PATH: "/bin", CONVEX_DEPLOY_KEY: devKey });
		expect(cliEnvironment(ambient, resolveTarget({}, anonymous))).toEqual({
			PATH: "/bin",
			CONVEX_AGENT_MODE: "anonymous",
		});
	});
});

describe("email sender", () => {
	const names = (...list: string[]) => new Set(list);

	test("codes in the log count only on a local deployment", () => {
		expect(emailSender("local", names("AUTH_LOG_CODES"))).toEqual({
			sender: "log",
		});
		expect(emailSender("cloud", names("AUTH_LOG_CODES")).problem).toMatch(
			/AUTH_LOG_CODES is set on a cloud deployment/,
		);
	});

	test("a cloud deployment without Resend has no sender", () => {
		expect(emailSender("cloud", names())).toEqual({
			sender: "none",
			problem: "no email sender: set RESEND_API_KEY and AUTH_EMAIL_FROM",
		});
	});

	test("Resend is a sender anywhere, but never alongside logged codes on the cloud", () => {
		const resend = names("RESEND_API_KEY", "AUTH_EMAIL_FROM");
		expect(emailSender("cloud", resend)).toEqual({ sender: "resend" });
		expect(emailSender("local", resend)).toEqual({ sender: "resend" });
		expect(
			emailSender(
				"cloud",
				names("RESEND_API_KEY", "AUTH_EMAIL_FROM", "AUTH_LOG_CODES"),
			).problem,
		).toBeDefined();
	});
});
