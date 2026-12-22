// End to end against a running local deployment: sign in, connect a model with a real key,
// start a lesson, say something, and watch the reply stream in. Start the deployment with
// `bunx convex dev --tail-logs always > LOG` and AUTH_LOG_CODES=1, then with the key in the
// environment: bun test/lesson.e2e.ts LOG <provider> <KEY_ENV_NAME>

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
		"Usage: bun test/lesson.e2e.ts LOG <provider> <KEY_ENV_NAME>",
	);
}

const site = "http://127.0.0.1:3211/api/auth";
const post = (path: string, body: object) =>
	fetch(`${site}${path}`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});

const email = `lesson${Date.now()}@example.test`;
await post("/email-otp/send-verification-otp", { email, type: "sign-in" });
let code = "";
for (let i = 0; i < 50 && !code; i++) {
	await Bun.sleep(100);
	code =
		(await Bun.file(log).text()).match(
			new RegExp(`sign in code for ${email}: (\\d{6})`),
		)?.[1] ?? "";
}
if (!code) {
	throw new Error(
		"No sign in code in the log (3 code requests a minute at most)",
	);
}
const session = (
	await post("/sign-in/email-otp", { email, otp: code })
).headers.get("set-auth-token");
if (!session) {
	throw new Error("Sign in failed");
}
const { token } = (await (
	await fetch(`${site}/convex/token`, {
		headers: { Authorization: `Bearer ${session}` },
	})
).json()) as { token: string };

const client = new ConvexClient("http://127.0.0.1:3210");
client.setAuth(async () => token);
await client.action(api.keys.save, { provider, key });
const threadId = await client.mutation(api.lessons.start, { provider });

const said =
	"I have an exam on computer networks next week. Where should we start?";
const sentAt = performance.now();
await client.mutation(api.lessons.send, { threadId, text: said });
console.log(`learner: ${said}`);

// Watch the reply the way the app will: the list of live streams, then each stream's deltas
// from its cursor, and the saved page for the finished reply.
let firstDelta = 0;
let deltaParts = 0;
const base = { threadId, paginationOpts: { numItems: 10, cursor: null } };
const cursors = new Map<string, number>();
let stopDeltas = () => {};
function followDeltas() {
	stopDeltas();
	stopDeltas = client.onUpdate(
		api.lessons.messages,
		{
			...base,
			streamArgs: {
				kind: "deltas",
				cursors: [...cursors].map(([streamId, cursor]) => ({
					streamId,
					cursor,
				})),
			},
		},
		(result) => {
			if (result.streams?.kind !== "deltas") {
				return;
			}
			let moved = false;
			for (const delta of result.streams.deltas) {
				if (delta.start === cursors.get(delta.streamId)) {
					firstDelta ||= performance.now() - sentAt;
					deltaParts += delta.parts.length;
					cursors.set(delta.streamId, delta.end);
					moved = true;
				}
			}
			if (moved) {
				followDeltas();
			}
		},
	);
}
const stopList = client.onUpdate(
	api.lessons.messages,
	{ ...base, streamArgs: { kind: "list" } },
	(result) => {
		if (result.streams?.kind !== "list") {
			return;
		}
		let added = false;
		for (const stream of result.streams.messages) {
			if (!cursors.has(stream.streamId)) {
				cursors.set(stream.streamId, 0);
				added = true;
			}
		}
		if (added) {
			followDeltas();
		}
	},
);
const done = new Promise<string>((resolve, reject) => {
	const stop = client.onUpdate(api.lessons.messages, base, (result) => {
		const reply = result.page.find(
			(m: { role: string; status: string }) =>
				m.role === "assistant" && m.status === "success",
		);
		const failed = result.page.find(
			(m: { status: string }) => m.status === "failed",
		);
		if (reply || failed) {
			stop();
			stopList();
			stopDeltas();
		}
		if (reply) {
			resolve(reply.text as string);
		}
		if (failed) {
			reject(new Error(`reply failed: ${JSON.stringify(failed)}`));
		}
	});
});
const reply = await done;
console.log(`tutor: ${reply}`);
console.log(
	`first stream delta after ${Math.round(firstDelta)} ms, saved after ${Math.round(performance.now() - sentAt)} ms, ${deltaParts} streamed parts`,
);
await client.close();
