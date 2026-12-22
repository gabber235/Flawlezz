// End to end against a running local deployment with the scripted tutor: sign in, open a
// home visit, see the tutor's greeting without the app's opening note, open the same visit
// again as on a reconnect, and read the proposal. Start the deployment with TUTOR_SCRIPT=1 and
// AUTH_LOG_CODES=1 and `bunx convex dev --tail-logs always > LOG`, then:
// bun test/home.e2e.ts LOG. CONVEX_URL and CONVEX_SITE_URL pick another deployment than the
// default ports.
import { ConvexClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";
import { scriptedProposal, scriptedReply } from "../convex/scripted.ts";

const url = process.env.CONVEX_URL ?? "http://127.0.0.1:3210";
const site = process.env.CONVEX_SITE_URL ?? "http://127.0.0.1:3211";
const log = Bun.argv[2];
if (!log) throw new Error("Pass the path of the convex dev log");

const auth = (path: string, body: object) =>
	fetch(`${site}/api/auth${path}`, {
		method: "POST",
		headers: { "Content-Type": "application/json" },
		body: JSON.stringify(body),
	});

/** Prints a step and stops the run when it is not what a learner should see. */
function step(name: string, value: unknown, expected: unknown) {
	const ok = JSON.stringify(value) === JSON.stringify(expected);
	console.log(`${ok ? "ok  " : "FAIL"} ${name}: ${JSON.stringify(value)}`);
	if (!ok) throw new Error(`${name}: expected ${JSON.stringify(expected)}`);
}

const email = `home${Date.now()}@example.test`;
await auth("/email-otp/send-verification-otp", { email, type: "sign-in" });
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
	await auth("/sign-in/email-otp", { email, otp: code })
).headers.get("set-auth-token");
if (!session) throw new Error("Sign in failed");
const { token } = (await (
	await fetch(`${site}/api/auth/convex/token`, {
		headers: { Authorization: `Bearer ${session}` },
	})
).json()) as { token: string };

const client = new ConvexClient(url);
client.setAuth(async () => token);
await client.mutation(api.profile.set, { goal: "Pass the CCNA" });
await client.mutation(api.notes.save, {
	key: "teaching: pace",
	text: "Short steps",
});

type Shown = { role: string; text: string; status: string };
const page = { numItems: 20, cursor: null };

/** The visit's messages once the tutor's greeting is saved. */
const greeted = (threadId: string) =>
	new Promise<Shown[]>((resolve, reject) => {
		const timer = setTimeout(
			() => reject(new Error("No greeting within 20 s")),
			20_000,
		);
		const stop = client.onUpdate(
			api.home.messages,
			{ threadId, paginationOpts: page },
			(result) => {
				const shown = result.page as Shown[];
				if (shown.some((m) => m.status === "failed")) {
					reject(new Error(`reply failed: ${JSON.stringify(shown)}`));
				}
				if (
					shown.some(
						(m) => m.role === "assistant" && m.status === "success" && m.text,
					)
				) {
					clearTimeout(timer);
					stop();
					resolve(shown);
				}
			},
		);
	});

const visitKey = crypto.randomUUID();
const first = await client.mutation(api.home.open, {
	visitKey,
	provider: "openrouter",
});
step("opens a fresh visit", first.fresh, true);
const shown = await greeted(first.threadId);
step(
	"shows only the greeting",
	shown.map((m) => [m.role, m.text]),
	[["assistant", scriptedReply]],
);
step(
	"hides the opening note",
	shown.some((m) => m.text.includes("Note from the app")),
	false,
);

const again = await client.mutation(api.home.open, {
	visitKey,
	provider: "openrouter",
});
step(
	"a reconnect finds the same visit",
	[again.threadId === first.threadId, again.fresh],
	[true, false],
);
await Bun.sleep(1500);
const after = await client.query(api.home.messages, {
	threadId: first.threadId,
	paginationOpts: page,
});
step("a reconnect greets no second time", after.page.length, 1);

const next = await client.query(api.home.next, { threadId: first.threadId });
step(
	"the greeting proposed a step with propose_next",
	[next?.pick.title, next?.pick.minutes, next?.alternatives.length],
	[
		scriptedProposal.pick.title,
		scriptedProposal.pick.minutes,
		scriptedProposal.alternatives.length,
	],
);
step(
	"an answered visit has nothing to retry",
	await client.mutation(api.home.retry, { threadId: first.threadId }),
	false,
);
console.log(`thread ${first.threadId}`);
await client.close();
