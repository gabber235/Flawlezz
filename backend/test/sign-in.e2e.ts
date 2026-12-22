// End to end against a running deployment: sign in with an email code, then save and list an
// own key. Start a local deployment with `bunx convex dev --tail-logs always > LOG` and
// AUTH_LOG_CODES=1, then: bun test/sign-in.e2e.ts LOG. CONVEX_URL and CONVEX_SITE_URL point it
// at another dev deployment; scripts/dev-check.ts does that with the log from `convex logs`.

import process from "node:process";
import { ConvexHttpClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";

const url = process.env.CONVEX_URL ?? "http://127.0.0.1:3210";
const site = process.env.CONVEX_SITE_URL ?? "http://127.0.0.1:3211";
const log = Bun.argv[2];
if (!log) throw new Error("Pass the path of the convex dev log");

const auth = (path: string, init: RequestInit = {}) =>
	fetch(`${site}/api/auth${path}`, {
		...init,
		headers: { "Content-Type": "application/json", ...init.headers },
	});

async function codeFor(email: string): Promise<string> {
	for (let i = 0; i < 50; i++) {
		const match = (await Bun.file(log as string).text()).match(
			new RegExp(`sign in code for ${email}: (\\d{6})`),
		);
		if (match?.[1]) return match[1];
		await Bun.sleep(100);
	}
	throw new Error("No code in the log");
}

/** Prints a step and stops the run when it is not what a learner should see. */
function step(name: string, value: unknown, expected: unknown) {
	const ok = JSON.stringify(value) === JSON.stringify(expected);
	console.log(`${ok ? "ok  " : "FAIL"} ${name}: ${JSON.stringify(value)}`);
	if (!ok) {
		throw new Error(`${name}: expected ${JSON.stringify(expected)}`);
	}
}

const sendCode = (email: string) =>
	auth("/email-otp/send-verification-otp", {
		method: "POST",
		body: JSON.stringify({ email, type: "sign-in" }),
	});

const email = `learner${Date.now()}@example.test`;
step("send code", (await sendCode(email)).status, 200);
const code = await codeFor(email);
step("code is 6 digits", /^\d{6}$/.test(code), true);

const wrong = await auth("/sign-in/email-otp", {
	method: "POST",
	body: JSON.stringify({ email, otp: code === "000000" ? "111111" : "000000" }),
});
step("wrong code", wrong.status, 400);

const signIn = await auth("/sign-in/email-otp", {
	method: "POST",
	body: JSON.stringify({ email, otp: code }),
});
const session = signIn.headers.get("set-auth-token");
step("right code", signIn.status, 200);
step("session token for the app", session !== null, true);

const jwt = (await (
	await auth("/convex/token", {
		headers: { Authorization: `Bearer ${session}` },
	})
).json()) as { token: string };

const client = new ConvexHttpClient(url);
const anonymous = await client
	.action(api.keys.save, {
		provider: "anthropic",
		key: "sk-ant-e2e-secret-WXYZ",
	})
	.then(
		() => "saved",
		(e: Error) => e.message.match(/Sign in first/)?.[0] ?? e.message,
	);
step("save key signed out", anonymous, "Sign in first");

client.setAuth(jwt.token);
step("signed in as", (await client.query(api.auth.me, {}))?.email, email);
await client.action(api.keys.save, {
	provider: "anthropic",
	key: "sk-ant-e2e-secret-WXYZ",
});
step("keys the app sees", await client.query(api.keys.list, {}), [
	{ hint: "WXYZ", provider: "anthropic" },
]);

// Signing out ends the session: the Convex token the app still holds stops working at once.
const signOut = await auth("/sign-out", {
	method: "POST",
	headers: { Authorization: `Bearer ${session}` },
	body: "{}",
});
step("sign out", signOut.status, 200);
const afterSignOut = await client.query(api.keys.list, {}).then(
	() => "still reachable",
	(e: Error) => e.message.match(/Sign in first/)?.[0] ?? e.message,
);
step("keys with the old token", afterSignOut, "Sign in first");

// Code requests are limited to 3 a minute per client, counting the one at the start.
const flood = `flood${Date.now()}@example.test`;
const statuses: number[] = [];
for (let i = 0; i < 4; i++) {
	statuses.push((await sendCode(flood)).status);
}
step(
	"four more code requests in the same minute",
	statuses,
	[200, 200, 429, 429],
);
