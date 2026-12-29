// Deleting a lesson: gone for the learner at once, and everything it held after that.

import { beforeEach, expect, test } from "bun:test";
import { api, components, internal } from "../convex/_generated/api.js";
import { openingNote } from "../convex/home.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
const page = { numItems: 20, cursor: null };

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
});

/** Runs the scheduled replies and clean up until nothing is left to run. */
async function settle(t: Backend) {
	for (let i = 0; i < 12; i++) {
		await Bun.sleep(10);
		await t.finishInProgressScheduledFunctions();
	}
}

async function lesson(t: Backend, email = "ada@example.test") {
	const { as, userId } = await signIn(t, email);
	const start = async (text: string) => {
		const threadId = await as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await as.mutation(api.lessons.send, { threadId, text });
		return threadId;
	};
	return { as, userId, start };
}

const held = (t: Backend, threadId: string) =>
	t.run(async (ctx) => ({
		lessons: (await ctx.db.query("lessons").collect()).length,
		drawings: (await ctx.db.query("drawings").collect()).length,
		pictures: (await ctx.db.query("pictures").collect()).length,
		// Logged model calls keep a file each.
		files:
			(await ctx.db.system.query("_storage").collect()).length -
			(await ctx.db.query("logs").collect()).length,
		recalls: (
			await ctx.db
				.query("recalls")
				.withIndex("by_thread_turn", (q) => q.eq("threadId", threadId))
				.collect()
		).length,
		thread: await ctx.runQuery(components.agent.threads.getThread, {
			threadId,
		}),
	}));

test("a deleted lesson is gone with all it held, and the others stay", async () => {
	const t = await testBackend();
	const { as, userId, start } = await lesson(t);
	const other = await start("Volcanoes");
	const threadId = await start("Zorblatts");
	await settle(t);
	await as.mutation(api.drawings.save, {
		threadId,
		expectedRevision: 0,
		book: "ink",
	});
	await as.mutation(api.drawings.save, {
		threadId: other,
		expectedRevision: 0,
		book: "lava",
	});
	await t.run(async (ctx) => {
		// More than one step clears.
		for (let i = 0; i < 60; i++) {
			await ctx.db.insert("pictures", {
				userId,
				file: await ctx.storage.store(new Blob([`p${i}`])),
				type: "image/jpeg",
				threadId,
				messageId: `m${i}`,
			});
			await ctx.db.insert("recalls", {
				threadId,
				turn: `t${i}`,
				candidates: [],
				kept: [],
				text: "Zorblatts",
			});
		}
	});

	await as.mutation(api.lessons.remove, { threadId });
	// At once, before anything is cleared.
	await expect(
		as.query(api.lessons.messages, { threadId, paginationOpts: page }),
	).rejects.toThrow("not yours");
	const listed = await as.query(api.lessons.list, { paginationOpts: page });
	expect(listed.page.map((l) => l.threadId)).toEqual([other]);
	expect(
		await t.run((ctx) => openingNote(ctx, userId, Date.now())),
	).not.toContain("Zorblatts");

	await settle(t);
	// A reply under way kept a recall after that. The last look finds it.
	const late = await t.run(async (ctx) => {
		await ctx.db.insert("recalls", {
			threadId,
			turn: "late",
			candidates: [],
			kept: [],
			text: "Zorblatts",
		});
		const jobs = await ctx.db.system.query("_scheduled_functions").collect();
		return jobs.filter(
			(j) => j.state.kind === "pending" && j.name.includes("lessons"),
		);
	});
	expect(late.map((j) => j.args[0])).toEqual([
		{ lessonId: expect.any(String), threadId, again: true },
	]);
	await t.mutation(internal.lessons.clear, late[0]?.args[0]);
	await settle(t);
	expect(await held(t, threadId)).toEqual({
		lessons: 1,
		drawings: 1,
		pictures: 0,
		files: 0,
		recalls: 0,
		thread: null,
	});
	expect(
		(
			await as.query(api.lessons.messages, {
				threadId: other,
				paginationOpts: page,
			})
		).page,
	).toHaveLength(2);
	// A retry after a lost answer.
	await as.mutation(api.lessons.remove, { threadId });
});

test("a lesson can be deleted while the tutor writes, and nothing comes back", async () => {
	const t = await testBackend();
	const { as, start } = await lesson(t);
	const threadId = await start("take your time");
	await Bun.sleep(30);
	await as.mutation(api.lessons.remove, { threadId });
	await settle(t);
	expect(await held(t, threadId)).toMatchObject({ lessons: 0, thread: null });
	const left = await t.run((ctx) =>
		ctx.runQuery(components.agent.messages.listMessagesByThreadId, {
			threadId,
			order: "asc",
			paginationOpts: page,
		}),
	);
	expect(left.page).toEqual([]);
});

test("nobody deletes someone else's lesson", async () => {
	const t = await testBackend();
	const { start } = await lesson(t);
	const threadId = await start("Private");
	await settle(t);
	const { as: bo } = await lesson(t, "bo@example.test");
	await bo.mutation(api.lessons.remove, { threadId });
	await expect(t.mutation(api.lessons.remove, { threadId })).rejects.toThrow(
		"Sign in first",
	);
	await settle(t);
	expect((await held(t, threadId)).lessons).toBe(1);
});
