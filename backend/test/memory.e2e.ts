// End to end memory check against a running local deployment, on a real key: notes recalled
// after the learner's message, the tutor's memory tools, the profile and grades. Start the
// deployment as for lesson.e2e.ts, then: bun test/memory.e2e.ts LOG <provider> <KEY_ENV_NAME>

import { ConvexClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";
import type { Provider } from "../convex/schema.ts";

const [log, provider, keyName] = Bun.argv.slice(2) as [
	string,
	Provider,
	string,
];
const key = process.env[keyName];
if (!(log && provider && key)) {
	throw new Error(
		"Usage: bun test/memory.e2e.ts LOG <provider> <KEY_ENV_NAME>",
	);
}

const site = "http://127.0.0.1:3211/api/auth";
const post = (path: string, body: object) =>
	fetch(`${site}${path}`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});

const email = `memory${Date.now()}@example.test`;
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
await client.action(api.keys.save, { provider, key });

// Notes from earlier lessons; only the first two bear on the question below.
for (const [k, text] of [
	["subnetting", "Keeps confusing /26 and /27: thinks /27 has more hosts"],
	["learning style", "Understands best from a worked example before rules"],
	["hobby", "Plays the cello in an amateur orchestra"],
	["languages", "Native Dutch speaker, studies in English"],
	["schedule", "Studies late in the evening after work"],
] as const) {
	await client.mutation(api.notes.save, { key: k, text });
}

const threadId = await client.mutation(api.lessons.start, { provider });
type Ui = { role: string; status: string; text: string; order: number };

async function turn(text: string) {
	const sentAt = performance.now();
	await client.mutation(api.lessons.send, { threadId, text });
	for (;;) {
		await Bun.sleep(300);
		const { page } = (await client.query(api.lessons.messages, {
			threadId,
			paginationOpts: { numItems: 50, cursor: null },
		})) as { page: Ui[] };
		const last = page.reduce((a, b) => (b.order >= a.order ? b : a));
		if (last.status === "failed") throw new Error(JSON.stringify(last));
		if (last.role === "assistant" && last.status === "success") {
			console.log(`\nlearner: ${text}`);
			console.log(
				`tutor (${Math.round(performance.now() - sentAt)} ms): ${last.text}`,
			);
			return;
		}
	}
}

await turn("Can we do subnetting? How many hosts fit in a /27 network?");
await turn(
	"32 minus 2, so 30. By the way, my exam is on 20 January 2027 and I want to pass the CCNA. Please remember that I like short answers.",
);
await turn("And a /26?");

console.log("\nnotes:", await client.query(api.notes.list, {}));
console.log("profile:", await client.query(api.profile.get, {}));
console.log("ideas:", await client.query(api.ideas.list, {}));
console.log("thread:", threadId);
await client.close();
