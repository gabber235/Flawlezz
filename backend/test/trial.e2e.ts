// End to end trial check against a running local deployment with HOSTED_OPENROUTER_API_KEY
// set: redeem an invite (make one with `convex run trials:createInvite`), run a trial lesson
// turn on our key, and show what it cost. bun test/trial.e2e.ts LOG <invite code>

import { ConvexClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";

const [log, inviteCode] = Bun.argv.slice(2) as [string, string];
if (!(log && inviteCode)) {
	throw new Error("Usage: bun test/trial.e2e.ts LOG <invite code>");
}

const site = "http://127.0.0.1:3211/api/auth";
const post = (path: string, body: object) =>
	fetch(`${site}${path}`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});

const email = `trial${Date.now()}@example.test`;
await post("/email-otp/send-verification-otp", { email, type: "sign-in" });
let code = "";
for (let i = 0; i < 50 && !code; i++) {
	await Bun.sleep(100);
	code =
		(await Bun.file(log).text()).match(
			new RegExp(`sign in code for ${email}: (\\d{6})`),
		)?.[1] ?? "";
}
if (!code) throw new Error("No sign in code in the log");
const session = (
	await post("/sign-in/email-otp", { email, otp: code })
).headers.get("set-auth-token");
if (!session) throw new Error("Sign in failed");
const { token } = (await (
	await fetch(`${site}/convex/token`, {
		headers: { Authorization: `Bearer ${session}` },
	})
).json()) as { token: string };

const client = new ConvexClient("http://127.0.0.1:3210");
client.setAuth(async () => token);
await client.mutation(api.trials.redeem, { code: inviteCode });
console.log("trial:", await client.query(api.trials.mine, {}));
const threadId = await client.mutation(api.lessons.start, {
	provider: "trial",
});
const sentAt = performance.now();
await client.mutation(api.lessons.send, {
	threadId,
	text: "I have a networking exam soon. Where do we start?",
});
type Ui = { role: string; status: string; text: string; order: number };
for (;;) {
	await Bun.sleep(300);
	const { page } = (await client.query(api.lessons.messages, {
		threadId,
		paginationOpts: { numItems: 20, cursor: null },
	})) as { page: Ui[] };
	const last = page.reduce((a, b) => (b.order >= a.order ? b : a));
	if (last.status === "failed") throw new Error(JSON.stringify(last));
	if (last.role === "assistant" && last.status === "success") {
		console.log(
			`tutor (${Math.round(performance.now() - sentAt)} ms): ${last.text}`,
		);
		break;
	}
}
console.log("trial after one turn:", await client.query(api.trials.mine, {}));
await client.close();
