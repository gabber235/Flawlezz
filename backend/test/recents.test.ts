// A lesson started from the home screen in the learner's recent lessons (lessons.list) and in
// the next home visit's note: listed under the step they agreed to, never under the app's hidden
// opening note, and never quoting that note as something the learner said.

import { beforeEach, describe, expect, test } from "bun:test";
import { api, components } from "../convex/_generated/api.js";
import {
	scriptedPrompts,
	scriptedReply,
	scriptedSteps,
	scriptedTools,
} from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

const page = { numItems: 20, cursor: null };
const hidden = "Note from the app";

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	scriptedPrompts.length = 0;
	scriptedTools.length = 0;
	scriptedSteps.next = undefined;
});

/** Lets the scheduled reply run; the scripted model streams on real timers. */
async function settle(t: Backend) {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

let visits = 0;

/**
 * Has the tutor propose `title` in a new home visit and presses Start on it. With `wait` false
 * the tutor's opening reply has not run yet.
 */
async function startFromHome(
	t: Backend,
	as: Learner,
	title: string,
	wait = true,
) {
	scriptedSteps.next = [
		[
			{
				type: "tool-call",
				toolCallId: crypto.randomUUID(),
				toolName: "propose_next",
				input: JSON.stringify({
					pick: { title, why: "It builds on routing", minutes: 5 },
					alternatives: [],
				}),
			},
		],
		[{ type: "text", text: `Next: ${title}.` }],
	];
	const { threadId: visit } = await as.mutation(api.home.open, {
		visitKey: `visit-${String(++visits).padStart(4, "0")}`,
		provider: "openrouter",
	});
	await settle(t);
	const shown = await as.query(api.home.next, { threadId: visit });
	const { threadId } = await as.mutation(api.home.startLesson, {
		threadId: visit,
		proposalId: shown?.proposalId ?? "",
	});
	if (wait) await settle(t);
	return threadId;
}

const recents = async (as: Learner) =>
	(await as.query(api.lessons.list, { paginationOpts: page })).page;

describe("lessons started from home in recent lessons", () => {
	test("listed under the agreed title before and after the tutor and the learner speak", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");

		const before = Date.now();
		const threadId = await startFromHome(t, ada, "Subnet masks", false);
		const queued = await recents(ada);
		expect(queued).toEqual([
			{
				threadId,
				provider: "openrouter",
				lastActivityAt: expect.any(Number),
				preview: "Subnet masks",
				finished: false,
			},
		]);
		const startedAt = queued[0]?.lastActivityAt ?? 0;
		expect(startedAt).toBeGreaterThanOrEqual(before);

		await settle(t);
		expect(await recents(ada)).toEqual(queued);

		await ada.mutation(api.lessons.send, {
			threadId,
			text: "A /24 leaves 8 bits for hosts",
		});
		await settle(t);
		const [after] = await recents(ada);
		expect(after?.preview).toBe("Subnet masks");
		expect(after?.lastActivityAt).toBeGreaterThan(startedAt);
		expect(JSON.stringify(await recents(ada))).not.toContain(hidden);
	});

	test("a long title is cut like any preview", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const title = `Subnet masks ${"and more ".repeat(12)}`.slice(0, 115);

		await startFromHome(t, ada, title);

		const [shown] = await recents(ada);
		expect(Array.from(shown?.preview ?? "").length).toBeLessThanOrEqual(80);
		expect(shown?.preview).toStartWith("Subnet masks and more");
		expect(shown?.preview).toEndWith("…");
	});

	test("a Start row from before previews were kept never shows the hidden note", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await startFromHome(t, ada, "Subnet masks", false);
		// What #87 alone stored: the opening note's id, with no activity time or preview.
		await t.run(async (ctx) => {
			const row = await ctx.db.query("lessons").first();
			if (row) {
				await ctx.db.patch(row._id, {
					lastActivityAt: undefined,
					preview: undefined,
				});
			}
		});

		// Before the tutor's reply the thread holds only the hidden note: nothing to list yet.
		expect(await recents(ada)).toEqual([]);

		// Only the tutor spoke: listed when it did, with no preview rather than the app's note.
		await settle(t);
		const reply = await t.run(async (ctx) => {
			const shown = await ctx.runQuery(
				components.agent.messages.listMessagesByThreadId,
				{
					threadId,
					order: "desc",
					excludeToolMessages: true,
					paginationOpts: { numItems: 1, cursor: null },
				},
			);
			return shown.page[0];
		});
		expect(reply?.message?.role).toBe("assistant");
		const [opened] = await recents(ada);
		expect(opened?.threadId).toBe(threadId);
		expect(opened?.preview).toBeNull();
		expect(opened?.lastActivityAt).toBe(reply?._creationTime);

		// The learner's first reply becomes the preview, not the note before it.
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "A /24 leaves 8 bits for hosts",
		});
		await settle(t);
		const [answered] = await recents(ada);
		expect(answered?.preview).toBe("A /24 leaves 8 bits for hosts");
		expect(JSON.stringify(await recents(ada))).not.toContain(hidden);
	});

	test("ordered with ordinary lessons by last activity, and each learner sees only their own", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		const ordinary = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.as.mutation(api.lessons.send, {
			threadId: ordinary,
			text: "Why do routers drop old entries?",
		});
		await settle(t);
		// An ordinary start nobody spoke in stays out of the list.
		await ada.as.mutation(api.lessons.start, { provider: "openrouter" });

		await Bun.sleep(2);
		const fromHome = await startFromHome(t, ada.as, "Subnet masks");
		expect((await recents(ada.as)).map((l) => [l.threadId, l.preview])).toEqual(
			[
				[fromHome, "Subnet masks"],
				[ordinary, "Why do routers drop old entries?"],
			],
		);

		await Bun.sleep(2);
		await ada.as.mutation(api.lessons.send, {
			threadId: ordinary,
			text: "And after a reboot?",
		});
		await settle(t);
		expect((await recents(ada.as)).map((l) => l.threadId)).toEqual([
			ordinary,
			fromHome,
		]);

		const theirs = await startFromHome(t, bo.as, "VLANs");
		expect(await recents(bo.as)).toEqual([
			{
				threadId: theirs,
				provider: "openrouter",
				lastActivityAt: expect.any(Number),
				preview: "VLANs",
				finished: false,
			},
		]);
		expect((await recents(ada.as)).map((l) => l.threadId)).not.toContain(
			theirs,
		);
	});

	test("the next home visit does not quote the hidden note as the learner", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await startFromHome(t, ada, "Subnet masks");

		await ada.mutation(api.home.open, {
			visitKey: "visit-after",
			provider: "openrouter",
		});
		await settle(t);

		const prompt = scriptedPrompts.at(-1) as {
			role: string;
			content: unknown;
		}[];
		const note = JSON.stringify(prompt[1]?.content ?? "");
		// The visit's own note is the only app note in it, and the lesson shows as it ended.
		expect(note.split(hidden)).toHaveLength(2);
		expect(note).not.toContain("pressed Start");
		expect(note).toContain("Recent lessons");
		expect(note).toContain(`You: ${scriptedReply}`);
		expect(note).not.toMatch(/Learner: \(Note/);
	});
});

describe("finding and naming a lesson", () => {
	const names = async (as: Learner, text: string) =>
		(await as.query(api.lessons.search, { text })).map((l) => l.preview);

	async function lesson(t: Backend, as: Learner, text: string) {
		const threadId = await as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await as.mutation(api.lessons.send, { threadId, text });
		await settle(t);
		return threadId;
	}

	test("a new name is listed, found and kept when they go on", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await lesson(t, ada, "hi can we do some maths");
		await lesson(t, ada, "Why does clay swell");

		await ada.mutation(api.lessons.rename, {
			threadId,
			name: "  Subnet   masks ",
		});
		expect(await names(ada, "maths")).toEqual([]);
		// The last word may still be unfinished.
		expect(await names(ada, "subn")).toEqual(["Subnet masks"]);
		await ada.mutation(api.lessons.send, { threadId, text: "And then?" });
		await settle(t);
		expect((await recents(ada)).map((l) => l.preview)).toEqual([
			"Subnet masks",
			"Why does clay swell",
		]);
	});

	test("nobody finds or names the lesson of another", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bob } = await signIn(t, "bob@example.test");
		const threadId = await lesson(t, ada, "Why does clay swell");
		expect(await names(bob, "clay")).toEqual([]);
		await expect(
			bob.mutation(api.lessons.rename, { threadId, name: "Mine" }),
		).rejects.toThrow();
		expect(await names(ada, "clay")).toEqual(["Why does clay swell"]);
	});

	test("a name has words and a limit", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await lesson(t, ada, "Why does clay swell");
		for (const name of ["  ", "a".repeat(121)]) {
			await expect(
				ada.mutation(api.lessons.rename, { threadId, name }),
			).rejects.toThrow("1 to 120");
		}
		expect(await names(ada, " ? ")).toEqual([]);
		const long = Array.from({ length: 20 }, (_, i) => `w${i}`).join("-");
		await ada.mutation(api.lessons.rename, { threadId, name: long });
		expect(await names(ada, long)).toEqual([long]);
	});
});
