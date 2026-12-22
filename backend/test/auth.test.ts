// Asking for a sign in code through Better Auth (convex/auth.ts), with Resend faked: a refused
// email must fail the request, so nobody waits for a code that was never sent.
import { afterEach, beforeEach, expect, mock, spyOn, test } from "bun:test";
import { createAuth } from "../convex/auth.ts";
import { testBackend } from "./setup.ts";

const settings = {
	BETTER_AUTH_SECRET: "a-test-secret-of-at-least-32-characters",
	CONVEX_SITE_URL: "https://flawlezz.example.test",
	RESEND_API_KEY: "re_fake",
	AUTH_EMAIL_FROM: "Flawlezz <codes@example.test>",
};
const before = { ...process.env };
const realFetch = globalThis.fetch;

beforeEach(() => {
	Object.assign(process.env, settings);
});
afterEach(() => {
	for (const name of Object.keys(settings)) {
		if (before[name] === undefined) delete process.env[name];
		else process.env[name] = before[name];
	}
	globalThis.fetch = realFetch;
	mock.restore();
});

/** Asks for a code while Resend answers with `status`. */
async function askForCode(status: number) {
	globalThis.fetch = (async () =>
		new Response("{}", { status })) as unknown as typeof fetch;
	const logged = spyOn(console, "error").mockImplementation(() => undefined);
	const t = await testBackend();
	const answer = await t.action(async (ctx) => {
		const response = await createAuth(ctx).handler(
			new Request(
				`${settings.CONVEX_SITE_URL}/api/auth/email-otp/send-verification-otp`,
				{
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({
						email: "learner@example.test",
						type: "sign-in",
					}),
				},
			),
		);
		return { status: response.status, body: await response.json() };
	});
	return { ...answer, logged: logged.mock.calls.flat().map(String).join("\n") };
}

test("a sent code answers success", async () => {
	const { status, body } = await askForCode(200);
	expect(status).toBe(200);
	expect(body).toEqual({ success: true });
});

test("a refused email fails the request and logs why", async () => {
	const { status, body, logged } = await askForCode(403);
	expect(status).toBe(502);
	expect(body).toMatchObject({ code: "CODE_NOT_SENT" });
	expect(logged).toContain("Resend refused the email: 403");
});
