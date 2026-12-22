// Plays learner cards against the real tutor and has two judges score every lesson.
//
//   secretspec run -- bun eval/run.ts fast            the fast set, after a prompt, tool or memory change
//   secretspec run -- bun eval/run.ts full            the full set, before a model switch
//   ... --model openai/gpt-6.2-sol                    try another tutor model (an OpenRouter id)
//   ... --only ccna-switching,python-defaults         some cards only
//   ... --save-baseline                               keep this run's means as the set's baseline
//
// Each lesson runs on its own in-process backend (convex-test), with the tutor, its tools and
// memory as deployed, on OPENROUTER_API_KEY. It fails on a hard fail both judges found in the
// same lesson, or when a dimension's mean drops more than 0.5 below the set's baseline; a hard
// fail only one judge found is a warning to read. Every run is saved in eval/runs/.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { listMessages, type MessageDoc } from "@convex-dev/agent";
import { createOpenRouter } from "@openrouter/ai-sdk-provider";
import { api, components } from "../convex/_generated/api.js";
import { defaultModels } from "../convex/models.ts";
import { signIn, testBackend } from "../test/setup.ts";
import {
	type Dimension,
	dimensions,
	judgeIds,
	judgeLesson,
	type Verdict,
} from "./judge.ts";
import { type Line, learnerModelId, learnerSays } from "./learner.ts";
import { fastSet, type Learner, learners } from "./learners.ts";

const args = Bun.argv.slice(2);
const flag = (name: string) => {
	const at = args.indexOf(name);
	return at >= 0 ? args[at + 1] : undefined;
};
const set = args[0];
if (set !== "fast" && set !== "full") {
	throw new Error(
		"Usage: bun eval/run.ts fast|full [--model id] [--only a,b] [--parallel n] [--save-baseline]",
	);
}
const key = process.env.OPENROUTER_API_KEY ?? "";
if (!key) throw new Error("OPENROUTER_API_KEY is not set (secretspec run)");

const only = flag("--only")?.split(",");
const cards = (set === "fast" ? fastSet : learners).filter(
	(l) => !only || only.includes(l.id),
);
const tutorModel = flag("--model") ?? defaultModels.openrouter;
const parallel = Number(flag("--parallel") ?? 3);

// The tutor reads its model from here (convex/tutor.ts) and its keys secret for sealing.
delete process.env.TUTOR_SCRIPT;
process.env.TUTOR_MODEL = tutorModel;
process.env.KEYS_SECRET ??= btoa(
	String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
);

const openRouter = createOpenRouter({ apiKey: key });
const withCost = (id: string): LanguageModelV4 =>
	openRouter(id, { usage: { include: true } });
const learnerModel = withCost(learnerModelId);
const judges = judgeIds.map((id) => ({ id, model: withCost(id) }));

type Backend = Awaited<ReturnType<typeof testBackend>>;

/** Waits for the tutor's reply to the last message and returns its text. */
async function replyTo(t: Backend, threadId: string): Promise<string> {
	for (let i = 0; i < 600; i++) {
		await Bun.sleep(50);
		await t.finishInProgressScheduledFunctions();
		const docs = await messagesOf(t, threadId);
		const lastUser = docs.findLastIndex((d) => d.message?.role === "user");
		const after = docs.slice(lastUser + 1);
		const failed = after.find((d) => d.status === "failed");
		if (failed) throw new Error(`The tutor failed: ${failed.error ?? "?"}`);
		const answer = after.findLast(
			(d) =>
				d.message?.role === "assistant" && d.status === "success" && d.text,
		);
		if (answer && !(await pending(t))) return answer.text ?? "";
	}
	throw new Error("No reply within 30 seconds of checks");
}

const pending = (t: Backend) =>
	t.run(
		async (ctx) =>
			(
				await ctx.db.system
					.query("_scheduled_functions")
					.filter((q) => q.eq(q.field("state.kind"), "pending"))
					.collect()
			).length > 0,
	);

const messagesOf = (t: Backend, threadId: string): Promise<MessageDoc[]> =>
	t.run(async (ctx) => {
		const { page } = await listMessages(ctx, components.agent, {
			threadId,
			paginationOpts: { numItems: 1000, cursor: null },
		});
		return page.sort((a, b) => a.order - b.order || a.stepOrder - b.stepOrder);
	});

const short = (value: unknown) => {
	const text = typeof value === "string" ? value : JSON.stringify(value);
	return text.length > 400 ? `${text.slice(0, 400)}…` : text;
};

type Part = { type: string; [k: string]: unknown };

function lineOf(role: string, part: Part): string | null {
	switch (part.type) {
		case "text":
			return part.text
				? `${role === "user" ? "LEARNER" : "TUTOR"}: ${part.text}`
				: null;
		case "tool-call":
			return `  [tool ${String(part.toolName)}] ${short(part.input ?? part.args)}`;
		case "tool-result":
			return `  [result ${String(part.toolName)}] ${short(part.output ?? part.result)}`;
		default:
			return null;
	}
}

/** The lesson as the judges read it: what was said, and every tool call with its result. */
function transcriptOf(docs: MessageDoc[]): string {
	return docs
		.flatMap(({ message }) => {
			if (!message) return [];
			const parts: Part[] =
				typeof message.content === "string"
					? [{ type: "text", text: message.content }]
					: (message.content as Part[]);
			return parts.map((p) => lineOf(message.role, p));
		})
		.filter((l): l is string => l !== null)
		.join("\n");
}

const profileLine = (p: { goal: string | null; examDate: string | null }) =>
	`goal ${p.goal ?? "(none)"}, exam date ${p.examDate ?? "(none)"}`;

type Played = {
	id: string;
	transcript: string;
	state: string;
	costUsd: { tutor: number; learner: number; judges: number };
	verdicts: Verdict[];
	error?: string;
};

async function play(card: Learner): Promise<Played> {
	const costUsd = { tutor: 0, learner: 0, judges: 0 };
	const played: Played = {
		id: card.id,
		transcript: "",
		state: "",
		costUsd,
		verdicts: [],
	};
	try {
		const t = await testBackend();
		const me = await signIn(t, `${card.id}@eval.test`);
		await me.as.action(api.keys.save, { provider: "openrouter", key });
		const lessons: string[] = [];
		for (const [lesson, opening] of card.openings.entries()) {
			const threadId = await me.as.mutation(api.lessons.start, {
				provider: "openrouter",
			});
			const lines: Line[] = [];
			let say: string | null = opening;
			while (say) {
				await me.as.mutation(api.lessons.send, { threadId, text: say });
				lines.push({ who: "learner", text: say });
				lines.push({ who: "tutor", text: await replyTo(t, threadId) });
				if (lines.length >= card.turns * 2) break;
				const next = await learnerSays(learnerModel, card, lesson, lines);
				costUsd.learner += next.costUsd;
				say = next.text;
			}
			lessons.push(
				`--- Lesson ${lesson + 1} ---\n${transcriptOf(await messagesOf(t, threadId))}`,
			);
		}
		played.transcript = lessons.join("\n\n");
		const notes = await me.as.query(api.notes.list, {});
		played.state = [
			`Profile: ${profileLine(await me.as.query(api.profile.get, {}))}`,
			`Notes:\n${notes.map((n) => `- ${n.key}: ${n.text}`).join("\n") || "(none)"}`,
			`Graded ideas: ${(await me.as.query(api.ideas.list, {})).map((i) => i.name).join(", ") || "(none)"}`,
		].join("\n");
		costUsd.tutor = await t.run(async (ctx) =>
			(await ctx.db.query("usage").collect()).reduce(
				(sum, u) => sum + (u.costUsd ?? 0),
				0,
			),
		);
		played.verdicts = await Promise.all(
			judges.map(({ id, model }) =>
				judgeLesson(model, id, card, played.transcript, played.state),
			),
		);
		costUsd.judges = played.verdicts.reduce((s, v) => s + v.costUsd, 0);
	} catch (error) {
		played.error = error instanceof Error ? error.message : String(error);
	}
	return played;
}

async function pool<T, R>(
	items: T[],
	size: number,
	run: (item: T) => Promise<R>,
): Promise<R[]> {
	const results: R[] = [];
	let next = 0;
	const worker = async () => {
		while (next < items.length) {
			const at = next++;
			results[at] = await run(items[at] as T);
			console.log(`  played ${at + 1}: ${(items[at] as Learner).id}`);
		}
	};
	await Promise.all(
		Array.from({ length: Math.min(size, items.length) }, worker),
	);
	return results;
}

console.log(
	`${set} set: ${cards.length} learners, tutor ${tutorModel}, learner ${learnerModelId}, judges ${judgeIds.join(" + ")}`,
);
const started = Date.now();
const results = await pool(cards, parallel, play);

const mean = (xs: number[]) =>
	xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : 0;
const scoreOf = (p: Played, d: Dimension) =>
	mean(p.verdicts.map((v) => v[d].score));
const judged = results.filter((r) => !r.error);

/** A hard fail rule counts when every judge found it in the lesson; one judge alone warns. */
const rulesOf = (v: Verdict) => new Set(v.hardFails.map((f) => f.rule));
const agreed = (p: Played): string[] =>
	[...rulesOf(p.verdicts[0] as Verdict)].filter((rule) =>
		p.verdicts.every((v) => rulesOf(v).has(rule)),
	);
const quotesFor = (p: Played, rules: (rule: string) => boolean) =>
	p.verdicts.flatMap((v) =>
		v.hardFails
			.filter((f) => rules(f.rule))
			.map((f) => `${p.id}: ${f.rule} (${v.judge}): ${short(f.quote)}`),
	);
const means = Object.fromEntries(
	dimensions.map((d) => [d, mean(judged.map((p) => scoreOf(p, d)))]),
) as Record<Dimension, number>;

const fixed = (n: number) => n.toFixed(1);
console.log(
	`\n${"learner".padEnd(26)}${dimensions.map((d) => d.padStart(9)).join("")}  hard fails`,
);
for (const p of results) {
	if (p.error) {
		console.log(`${p.id.padEnd(26)}ERROR ${p.error}`);
		continue;
	}
	const fails = agreed(p);
	const single = [
		...new Set(p.verdicts.flatMap((v) => [...rulesOf(v)])),
	].filter((r) => !fails.includes(r));
	console.log(
		`${p.id.padEnd(26)}${dimensions.map((d) => fixed(scoreOf(p, d)).padStart(9)).join("")}  ${[...fails, ...single.map((r) => `(${r})`)].join(", ")}`,
	);
}

const baselinePath = new URL("./baseline.json", import.meta.url).pathname;
const baselines = (await Bun.file(baselinePath).exists())
	? ((await Bun.file(baselinePath).json()) as Record<
			string,
			{ model: string; means: Record<Dimension, number> }
		>)
	: {};
const baseline = baselines[set];
console.log(
	`${"mean".padEnd(26)}${dimensions.map((d) => fixed(means[d]).padStart(9)).join("")}`,
);
if (baseline) {
	console.log(
		`${`baseline (${baseline.model})`.slice(0, 25).padEnd(26)}${dimensions.map((d) => fixed(baseline.means[d] ?? 0).padStart(9)).join("")}`,
	);
}

const total = results.reduce(
	(s, r) => s + r.costUsd.tutor + r.costUsd.learner + r.costUsd.judges,
	0,
);
console.log(
	`\n$${total.toFixed(2)} (tutor $${mean(results.map((r) => r.costUsd.tutor)).toFixed(3)}, learner $${mean(results.map((r) => r.costUsd.learner)).toFixed(3)}, judges $${mean(results.map((r) => r.costUsd.judges)).toFixed(3)} per learner), ${Math.round((Date.now() - started) / 1000)} s`,
);

const runPath = new URL(
	`./runs/${new Date().toISOString().replaceAll(":", "-")}-${set}.json`,
	import.meta.url,
).pathname;
await Bun.write(
	runPath,
	JSON.stringify(
		{ set, tutorModel, learnerModelId, judgeIds, means, results },
		null,
		2,
	),
);
console.log(`Saved ${runPath}`);

if (args.includes("--save-baseline")) {
	baselines[set] = { model: tutorModel, means };
	await Bun.write(baselinePath, `${JSON.stringify(baselines, null, 2)}\n`);
	console.log(`Saved the ${set} baseline`);
}

const problems = [
	...results.filter((r) => r.error).map((r) => `${r.id} did not finish`),
	...judged.flatMap((p) => quotesFor(p, (r) => agreed(p).includes(r))),
	...(baseline
		? dimensions
				.filter((d) => means[d] < (baseline.means[d] ?? 0) - 0.5)
				.map(
					(d) =>
						`${d} dropped to ${fixed(means[d])} from ${fixed(baseline.means[d])}`,
				)
		: []),
];
const warnings = judged.flatMap((p) =>
	quotesFor(p, (r) => !agreed(p).includes(r)),
);
if (warnings.length) {
	console.log(
		`\nOne judge only (read, not a fail)\n${warnings.map((w) => `- ${w}`).join("\n")}`,
	);
}
if (problems.length) {
	console.log(`\nFAIL\n${problems.map((p) => `- ${p}`).join("\n")}`);
	process.exit(1);
}
console.log("\nPASS");
process.exit(0);
