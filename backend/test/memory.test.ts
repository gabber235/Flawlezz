import { beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
import { scriptedJudgePrompts, scriptedPrompts } from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	scriptedPrompts.length = 0;
});

async function say(t: Backend, as: Learner, threadId: string, text: string) {
	await as.mutation(api.lessons.send, { threadId, text });
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

/** What the tutor was last sent, as role and text per message. */
function lastPrompt(): { role: string; text: string }[] {
	const prompt = scriptedPrompts.at(-1) as {
		role: string;
		content: string | { type: string; text?: string }[];
	}[];
	return prompt.map((m) => ({
		role: m.role,
		text:
			typeof m.content === "string"
				? m.content
				: m.content.map((p) => p.text ?? "").join("\n"),
	}));
}

const recallsOf = (t: Backend, threadId: string) =>
	t.run((ctx) =>
		ctx.db
			.query("recalls")
			.filter((q) => q.eq(q.field("threadId"), threadId))
			.collect(),
	);

describe("notes", () => {
	test("a learner sees, fixes and deletes only their own notes", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");

		await ada.as.mutation(api.notes.save, {
			key: " Exam  Date ",
			text: "20 January",
		});
		await ada.as.mutation(api.notes.save, {
			key: "exam date",
			text: "21 January",
		});
		expect(await ada.as.query(api.notes.list, {})).toEqual([
			{ key: "exam date", text: "21 January" },
		]);
		expect(await bo.as.query(api.notes.list, {})).toEqual([]);
		await bo.as.mutation(api.notes.remove, { key: "exam date" });
		expect(await ada.as.query(api.notes.list, {})).toHaveLength(1);

		await ada.as.mutation(api.notes.remove, { key: "Exam date" });
		expect(await ada.as.query(api.notes.list, {})).toEqual([]);
		await expect(
			ada.as.mutation(api.notes.save, { key: "", text: "x" }),
		).rejects.toThrow("key");
		await expect(t.query(api.notes.list, {})).rejects.toThrow("Sign in first");
	});
});

describe("recall", () => {
	/** So many other notes that the ones that matter have to be found. */
	const others = async (as: Awaited<ReturnType<typeof signIn>>["as"]) => {
		for (let i = 0; i < 9; i++) {
			await as.mutation(api.notes.save, { key: `other${i}`, text: `Zz${i}` });
		}
	};

	test("with few notes the reply waits for no helper", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.notes.save, {
			key: "routers",
			text: "Mixes up router entries",
		});
		scriptedJudgePrompts.length = 0;
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await say(t, ada.as, threadId, "Hello");
		expect(lastPrompt().at(-1)?.text).toContain("Mixes up router entries");
		expect(scriptedJudgePrompts).toHaveLength(0);
		const [note] = await t.run((ctx) => ctx.db.query("notes").collect());
		expect(note?.embedding).toBeUndefined();
	});

	test("kept notes go after the learner's message and stay there in later turns", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.notes.save, {
			key: "routers",
			text: "Mixes up router entries and switch tables",
		});
		await ada.as.mutation(api.notes.save, {
			key: "cooking",
			text: "Likes baking bread",
		});
		await others(ada.as);
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});

		await say(t, ada.as, threadId, "How do router entries expire?");
		const first = lastPrompt();
		const asked = first.findLast((m) => m.role === "user");
		expect(asked?.text).toStartWith("How do router entries expire?");
		expect(asked?.text).toContain("<recalled_notes>");
		expect(asked?.text).toContain("routers: Mixes up router entries");

		await say(t, ada.as, threadId, "And router tables in general?");
		const second = lastPrompt();
		// The first message carries the same notes as before, so the context stays the same.
		expect(second.find((m) => m.text.startsWith("How do router"))?.text).toBe(
			asked?.text,
		);
		// The router note is still in context, so it is not recalled again.
		const [, later] = await recallsOf(t, threadId);
		const routers = (await recallsOf(t, threadId))[0]?.kept ?? [];
		expect(routers).toHaveLength(1);
		expect(later?.kept).not.toContain(routers[0]);
	});

	test("with helpers off nothing is recalled by itself", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.profile.setHelpers, { on: false });
		expect((await ada.as.query(api.profile.get, {})).helpers).toBe(false);
		await ada.as.mutation(api.notes.save, {
			key: "routers",
			text: "Mixes up router entries",
		});
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});

		await say(t, ada.as, threadId, "How do router entries expire?");
		expect(lastPrompt().at(-1)?.text).toBe("How do router entries expire?");
		expect(await recallsOf(t, threadId)).toEqual([]);
		const [note] = await t.run((ctx) => ctx.db.query("notes").collect());
		expect(note?.embedding).toBeUndefined();
	});

	test("meaning search embeds notes once and again after they change", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.notes.save, {
			key: "queues",
			text: "Packets drop when the queue is full",
		});
		await others(ada.as);
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await say(t, ada.as, threadId, "Why do packets drop?");
		const embedded = async () =>
			(await t.run((ctx) => ctx.db.query("notes").collect()))[0];
		expect((await embedded())?.embedModel).toBe("scripted-words");

		await ada.as.mutation(api.notes.save, {
			key: "queues",
			text: "Packets drop when buffers overflow",
		});
		expect((await embedded())?.embedding).toBeUndefined();
	});

	test("a retried turn keeps the recall its first attempt saved", async () => {
		const t = await testBackend();
		const [a, b] = await t.run(async (ctx) => [
			await ctx.db.insert("notes", { userId: "u", key: "a", text: "A" }),
			await ctx.db.insert("notes", { userId: "u", key: "b", text: "B" }),
		]);
		const turn = { threadId: "thread", turn: "turn-1", candidates: [a!, b!] };
		const first = await t.mutation(internal.recall.keep, {
			...turn,
			kept: [a!],
			text: "first",
		});
		const again = await t.mutation(internal.recall.keep, {
			...turn,
			kept: [b!],
			text: "second",
		});
		expect(again).toEqual(first);
	});
});

describe("profile", () => {
	test("the goal and exam date end the tutor's instructions", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await ada.as.mutation(api.profile.set, {
			goal: "Pass the networking exam",
			examDate: "2027-01-20",
		});
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await say(t, ada.as, threadId, "Hi");
		const system = lastPrompt()[0];
		expect(system?.role).toBe("system");
		expect(system?.text).toEndWith(
			"About this learner:\n- Goal: Pass the networking exam\n- Exam date: 2027-01-20",
		);

		await ada.as.mutation(api.profile.set, { goal: "" });
		expect(await ada.as.query(api.profile.get, {})).toEqual({
			goal: null,
			examDate: "2027-01-20",
			helpers: true,
		});
		await expect(
			ada.as.mutation(api.profile.set, { examDate: "next week" }),
		).rejects.toThrow("YYYY-MM-DD");
	});
});

describe("ideas", () => {
	test("grades move an idea's next review and strength", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const grade = (g: "again" | "hard" | "good" | "easy") =>
			t.mutation(internal.ideas.gradeFor, {
				userId: ada.userId,
				name: "Subnet masks",
				grade: g,
			});

		const good = await grade("good");
		expect(good.dueInDays).toBeGreaterThan(1);
		const again = await grade("again");
		expect(again.dueInDays).toBeLessThan(good.dueInDays);

		const [idea] = await ada.as.query(api.ideas.list, {});
		expect(idea?.name).toBe("subnet masks");
		expect(idea?.strength).toBeGreaterThan(0.5);
		expect(idea?.strength).toBeLessThanOrEqual(1);
		const reviews = await t.run((ctx) => ctx.db.query("reviews").collect());
		expect(reviews.map((r) => r.revlog.rating)).toEqual([3, 1]);
	});
});

describe("scheduler", () => {
	test("matches ts-fsrs's DefaultScheduler for FSRS-7", async () => {
		const { DefaultScheduler, Rating } = await import("ts-fsrs");
		const { scheduler } = await import("../convex/ideas.ts");
		const reference = await DefaultScheduler({ enableFuzz: false });
		const grades = [
			Rating.Good,
			Rating.Again,
			Rating.Hard,
			Rating.Easy,
			Rating.Good,
		];
		let ours = scheduler.newCard({ now: new Date("2026-12-14T10:00:00Z") });
		let theirs = reference.newCard({ now: new Date("2026-12-14T10:00:00Z") });
		let now = new Date("2026-12-14T10:00:00Z");
		for (const grade of grades) {
			ours = scheduler.review({ card: ours, now, grade }).card;
			theirs = reference.review({ card: theirs, now, grade }).card;
			expect(ours.dueAt).toEqual(theirs.dueAt);
			expect(ours.stability).toBe(theirs.stability);
			now = ours.dueAt;
		}
	});
});
