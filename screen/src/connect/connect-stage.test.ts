import { describe, expect, test } from "bun:test";
import type { SignIn } from "@flawlezz/protocol";
import { connectStage } from "./connect-stage.ts";

const signingIn = (signIn: Partial<SignIn>) =>
	connectStage({
		signIn: {
			provider: "openai",
			method: "account",
			phase: "waiting",
			...signIn,
		},
	});

describe("connectStage", () => {
	test("offers the choices when nothing is happening", () => {
		expect(connectStage({})).toEqual({ stage: "choose" });
		expect(
			connectStage({ problem: "OpenAI did not accept that key." }),
		).toEqual({ stage: "choose", problem: "OpenAI did not accept that key." });
	});

	test("starts with what the provider says, if anything", () => {
		expect(signingIn({})).toEqual({
			stage: "signing-in",
			provider: "openai",
			method: "account",
			step: { kind: "starting" },
		});
		expect(signingIn({ note: "Opening the sign in page" })).toMatchObject({
			step: { kind: "starting", note: "Opening the sign in page" },
		});
	});

	test("waits on the browser, with the paste fallback once it is asked", () => {
		expect(signingIn({ browserUrl: "https://auth.test" })).toMatchObject({
			step: { kind: "browser", url: "https://auth.test", canPaste: false },
		});
		expect(
			signingIn({
				browserUrl: "https://auth.test",
				ask: { kind: "code", message: "Paste" },
			}),
		).toMatchObject({ step: { kind: "browser", canPaste: true } });
	});

	test("a real question wins over the browser page", () => {
		const ask = {
			kind: "select",
			message: "Which plan?",
			options: [{ id: "plus", label: "Plus" }],
		} as const;
		expect(signingIn({ browserUrl: "https://auth.test", ask })).toMatchObject({
			step: { kind: "ask", ask },
		});
	});

	test("shows a device code to type on the provider's page", () => {
		expect(
			signingIn({
				deviceCode: {
					code: "ABCD-1234",
					url: "https://github.com/login/device",
				},
			}),
		).toMatchObject({
			step: {
				kind: "device",
				code: "ABCD-1234",
				url: "https://github.com/login/device",
			},
		});
	});

	test("asks for a key, and shows the check afterwards", () => {
		expect(
			signingIn({
				method: "key",
				ask: { kind: "secret", message: "Enter key" },
			}),
		).toMatchObject({
			method: "key",
			step: { kind: "ask", ask: { kind: "secret" } },
		});
		expect(
			signingIn({ phase: "checking", browserUrl: "https://auth.test" }),
		).toMatchObject({ step: { kind: "checking" } });
	});
});
