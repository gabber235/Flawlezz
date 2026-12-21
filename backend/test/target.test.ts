// The dev scripts' guard (scripts/target.ts): they reach a local or cloud dev deployment and
// refuse anything else before running a Convex command.
import { describe, expect, test } from "bun:test";
import { resolveTarget } from "../scripts/target.ts";

const local = (deployment: string) => ({
	CONVEX_DEPLOYMENT: deployment,
	CONVEX_URL: "https://u.example",
	CONVEX_SITE_URL: "https://s.example",
});

describe("dev script target", () => {
	test("a dev deploy key reaches its deployment", () => {
		const target = resolveTarget(
			{ CONVEX_DEPLOY_KEY: "dev:calm-fox-123|secret" },
			{},
		);
		expect(target).toMatchObject({
			kind: "cloud",
			name: "calm-fox-123",
			url: "https://calm-fox-123.convex.cloud",
			site: "https://calm-fox-123.convex.site",
		});
	});

	for (const key of [
		"prod:calm-fox-123|s",
		"preview:calm-fox-123|s",
		"project:t:p|s",
		"s",
	]) {
		test(`refuses the deploy key ${key.split("|")[0]}`, () => {
			expect(() =>
				resolveTarget({ CONVEX_DEPLOY_KEY: key }, local("dev:x")),
			).toThrow(/only run on a dev deployment/);
		});
	}

	test("reads a local or cloud dev deployment from .env.local", () => {
		expect(resolveTarget({}, local("anonymous:anonymous-agent"))).toMatchObject(
			{
				kind: "local",
				cliEnv: { CONVEX_AGENT_MODE: "anonymous" },
			},
		);
		expect(resolveTarget({}, local("dev:calm-fox-123"))).toMatchObject({
			kind: "cloud",
			name: "calm-fox-123",
			site: "https://s.example",
		});
	});

	test("refuses a production deployment in .env.local", () => {
		expect(() => resolveTarget({}, local("prod:calm-fox-123"))).toThrow(
			/only run on a dev deployment/,
		);
	});

	test("asks for a deployment when none is configured", () => {
		expect(() => resolveTarget({}, {})).toThrow(/No deployment configured/);
	});
});
