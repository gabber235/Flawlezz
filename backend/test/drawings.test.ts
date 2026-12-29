// A lesson's drawings: read and replaced by its learner only, and never over a newer version.

import { beforeEach, expect, test } from "bun:test";
import { api } from "../convex/_generated/api.js";
import { limits } from "../convex/drawings.ts";
import { signIn, testBackend } from "./setup.ts";

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
});

async function setup() {
	const t = await testBackend();
	const { as } = await signIn(t, "ada@example.test");
	const start = () => as.mutation(api.lessons.start, { provider: "anthropic" });
	const threadId = await start();
	const save = (expectedRevision: number, book: string, thread = threadId) =>
		as.mutation(api.drawings.save, {
			threadId: thread,
			expectedRevision,
			book,
		});
	const load = (thread = threadId) =>
		as.query(api.drawings.load, { threadId: thread });
	return { t, start, threadId, save, load };
}

test("each lesson has its own drawings, and the newest replace the old", async () => {
	const { t, start, save, load } = await setup();
	const other = await start();
	expect(await load()).toBeNull();
	expect(await save(0, "one")).toEqual({ revision: 1, conflict: false });
	expect(await save(1, "two")).toEqual({ revision: 2, conflict: false });
	expect(await load()).toEqual({ revision: 2, book: "two" });
	expect(await load(other)).toBeNull();
	expect(await t.run((ctx) => ctx.db.query("drawings").collect())).toHaveLength(
		1,
	);
});

test("a device that is behind changes nothing and hears so", async () => {
	const { save, load } = await setup();
	await save(0, "mac");
	expect(await save(0, "phone")).toEqual({ revision: 1, conflict: true });
	expect(await load()).toEqual({ revision: 1, book: "mac" });
	expect(await save(1, "both")).toEqual({ revision: 2, conflict: false });
});

test("a save whose answer was lost can be repeated", async () => {
	const { save, load } = await setup();
	await save(0, "one");
	expect(await save(0, "one")).toEqual({ revision: 1, conflict: false });
	expect(await load()).toEqual({ revision: 1, book: "one" });
});

test("only the learner of the lesson reads or changes them", async () => {
	const { t, threadId, save } = await setup();
	await save(0, "private");
	const { as: other } = await signIn(t, "bob@example.test");
	for (const who of [other, t]) {
		await expect(who.query(api.drawings.load, { threadId })).rejects.toThrow();
		await expect(
			who.mutation(api.drawings.save, {
				threadId,
				expectedRevision: 1,
				book: "mine",
			}),
		).rejects.toThrow();
	}
});

test("drawings are neither empty nor too large, counted in bytes", async () => {
	const { save, load } = await setup();
	await expect(save(0, "")).rejects.toThrow("bytes");
	await expect(save(0, "é".repeat(limits.bookBytes / 2 + 1))).rejects.toThrow(
		"bytes",
	);
	expect(await load()).toBeNull();
});
