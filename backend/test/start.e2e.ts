// End to end against a running local deployment with the scripted tutor: sign in, open a
// home visit, have the tutor propose a 5 minute step, press Start twice at once and once more
// as a retry, and see one lesson the tutor opened with one reply. The scripted tutor cannot
// call tools, so the proposal is put in as the tutor's propose_next would, with the internal
// home:propose through `convex run` (admin access to the local deployment, no public setup).
// Start the deployment with TUTOR_SCRIPT=1 and AUTH_LOG_CODES=1 and
// `bunx convex dev --tail-logs always > LOG`, then: bun test/start.e2e.ts LOG. CONVEX_URL and
// CONVEX_SITE_URL pick another deployment than the default ports.
import { ConvexClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";
import { scriptedReply } from "../convex/scripted.ts";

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

const email = `start${Date.now()}@example.test`;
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

type Shown = { role: string; text: string; status: string };
const page = { numItems: 20, cursor: null };

/** A query's messages once the tutor's first reply is saved. */
const replied = (
	query: typeof api.home.messages | typeof api.lessons.messages,
	threadId: string,
) =>
	new Promise<Shown[]>((resolve, reject) => {
		const timer = setTimeout(
			() => reject(new Error("No reply within 20 s")),
			20_000,
		);
		const stop = client.onUpdate(
			query,
			{ threadId, paginationOpts: page },
			(result) => {
				const shown = result.page as Shown[];
				if (shown.some((m) => m.status === "failed")) {
					reject(new Error(`reply failed: ${JSON.stringify(shown)}`));
				}
				if (
					shown.some((m) => m.role === "assistant" && m.status === "success")
				) {
					clearTimeout(timer);
					stop();
					resolve(shown);
				}
			},
		);
	});

const visit = await client.mutation(api.home.open, {
	visitKey: crypto.randomUUID(),
	provider: "openrouter",
});
await replied(api.home.messages, visit.threadId);

// What the tutor's propose_next would keep after agreeing on 5 minutes instead of 20.
const proposal = {
	pick: {
		title: "Subnet masks",
		why: "It builds on routing",
		minutes: 5,
		scope: "Reading a /24 mask only",
	},
	alternatives: [],
};
const run = Bun.spawnSync(
	[
		"bunx",
		"convex",
		"run",
		"home:propose",
		JSON.stringify({ threadId: visit.threadId, proposal }),
	],
	{ stderr: "inherit" },
);
if (run.exitCode !== 0) throw new Error("convex run home:propose failed");
const next = await client.query(api.home.next, { threadId: visit.threadId });
step(
	"the proposal shows with an id",
	[
		next?.pick.title,
		next?.pick.why,
		next?.pick.minutes,
		next?.pick.scope,
		!!next?.proposalId,
	],
	[...Object.values(proposal.pick), true],
);
const proposalId = next?.proposalId ?? "";

await client
	.mutation(api.home.startLesson, {
		threadId: visit.threadId,
		proposalId: "not-this-one",
	})
	.then(
		() => step("an unknown proposal is refused", "started", "refused"),
		(e: Error) =>
			step(
				"an unknown proposal is refused",
				e.message.includes("Proposal changed"),
				true,
			),
	);

// Two taps at once, as a double tap or a retry racing the first.
const taps = await Promise.all([
	client.mutation(api.home.startLesson, {
		threadId: visit.threadId,
		proposalId,
	}),
	client.mutation(api.home.startLesson, {
		threadId: visit.threadId,
		proposalId,
	}),
]);
step("two Starts at once open one lesson", taps[0].threadId, taps[1].threadId);
const lesson = taps[0].threadId;
step("the lesson is not the home visit", lesson === visit.threadId, false);

const opened = await replied(api.lessons.messages, lesson);
step(
	"the tutor opens the lesson and nothing of the learner's comes first",
	opened.map((m) => [m.role, m.text]),
	[["assistant", scriptedReply]],
);

const retry = await client.mutation(api.home.startLesson, {
	threadId: visit.threadId,
	proposalId,
});
step("a retry returns the same lesson", retry.threadId, lesson);
await Bun.sleep(1500);
const after = await client.query(api.lessons.messages, {
	threadId: lesson,
	paginationOpts: page,
});
step("still one opening reply", after.page.length, 1);
console.log(`visit ${visit.threadId}, lesson ${lesson}`);
await client.close();
