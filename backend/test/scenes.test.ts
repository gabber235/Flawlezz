// Scene checkpoints: a lesson's scene is saved by its owner only, once per operation, and never
// over a newer one.

import { beforeEach, describe, expect, test } from "bun:test";
import process from "node:process";
import { api } from "../convex/_generated/api.js";
import { limits } from "../convex/scenes.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

beforeEach(() => {
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
});

async function lessonFor(as: Learner): Promise<string> {
	await as.action(api.keys.save, {
		provider: "anthropic",
		key: "sk-ant-test-key-1234",
	});
	return await as.mutation(api.lessons.start, { provider: "anthropic" });
}

async function setup() {
	const t = await testBackend();
	const { as: ada } = await signIn(t, "ada@example.test");
	return { t, ada, threadId: await lessonFor(ada) };
}

const save = (
	as: Learner,
	threadId: string,
	expectedRevision: number,
	scene: string,
	operationId: string = crypto.randomUUID(),
) =>
	as.mutation(api.scenes.save, {
		threadId,
		expectedRevision,
		operationId,
		scene,
	});

const load = (as: Learner, threadId: string) =>
	as.query(api.scenes.load, { threadId });

const rows = (t: Backend) =>
	t.run((ctx) => ctx.db.query("sceneCheckpoints").collect());

describe("saving a scene", () => {
	test("starts empty and gives back the newest checkpoint of that lesson", async () => {
		const { ada, threadId } = await setup();
		const other = await lessonFor(ada);
		expect(await load(ada, threadId)).toBeNull();

		expect(await save(ada, threadId, 0, "one")).toEqual({
			revision: 1,
			conflict: false,
		});
		expect(await save(ada, threadId, 1, "two")).toEqual({
			revision: 2,
			conflict: false,
		});
		expect(await load(ada, threadId)).toEqual({ revision: 2, scene: "two" });
		expect(await load(ada, other)).toBeNull();
	});

	test("refuses a stale or future revision without writing", async () => {
		const { t, ada, threadId } = await setup();
		expect(await save(ada, threadId, 3, "future")).toEqual({
			revision: 0,
			conflict: true,
		});
		await save(ada, threadId, 0, "one");
		expect(await save(ada, threadId, 0, "stale")).toEqual({
			revision: 1,
			conflict: true,
		});
		expect(await load(ada, threadId)).toEqual({ revision: 1, scene: "one" });
		expect(await rows(t)).toHaveLength(1);
	});

	test("lets one of two saves on the same revision win", async () => {
		const { t, ada, threadId } = await setup();
		const results = await Promise.all([
			save(ada, threadId, 0, "phone"),
			save(ada, threadId, 0, "laptop"),
		]);
		expect(results.map((r) => r.conflict).sort()).toEqual([false, true]);
		expect(results.map((r) => r.revision)).toEqual([1, 1]);
		expect(await rows(t)).toHaveLength(1);
	});
});

describe("retrying a save", () => {
	test("returns the first result, also after a newer save", async () => {
		const { t, ada, threadId } = await setup();
		const id = crypto.randomUUID();
		const first = await save(ada, threadId, 0, "one", id);
		expect(await save(ada, threadId, 0, "one", id)).toEqual(first);
		await save(ada, threadId, 1, "two");
		expect(await save(ada, threadId, 0, "one", id)).toEqual(first);
		expect(await load(ada, threadId)).toEqual({ revision: 2, scene: "two" });
		expect(await rows(t)).toHaveLength(2);
	});

	test("refuses an operation id reused for another save", async () => {
		const { ada, threadId } = await setup();
		const id = crypto.randomUUID();
		await save(ada, threadId, 0, "one", id);
		await expect(save(ada, threadId, 0, "other", id)).rejects.toThrow(
			"used for another save",
		);
		await expect(save(ada, threadId, 1, "one", id)).rejects.toThrow(
			"used for another save",
		);
		expect(await load(ada, threadId)).toEqual({ revision: 1, scene: "one" });
	});

	test("may save a conflicted operation once it is based on the newest", async () => {
		const { ada, threadId } = await setup();
		await save(ada, threadId, 0, "one");
		const id = crypto.randomUUID();
		expect((await save(ada, threadId, 0, "draft", id)).conflict).toBe(true);
		expect(await save(ada, threadId, 1, "merged", id)).toEqual({
			revision: 2,
			conflict: false,
		});
	});
});

describe("privacy", () => {
	test("hides a lesson from other learners and signed out callers", async () => {
		const { t, ada, threadId } = await setup();
		const id = crypto.randomUUID();
		await save(ada, threadId, 0, "private", id);
		const { as: ben } = await signIn(t, "ben@example.test");

		const missing = await load(ben, "no-such-thread").catch(String);
		expect(missing).toContain("This lesson is not yours");
		expect(await load(ben, threadId).catch(String)).toBe(missing);
		// Also with the owner's own operation, which would otherwise answer as a retry.
		await expect(save(ben, threadId, 0, "private", id)).rejects.toThrow(
			"This lesson is not yours",
		);
		await expect(save(ben, threadId, 1, "taken")).rejects.toThrow(
			"This lesson is not yours",
		);
		await expect(t.query(api.scenes.load, { threadId })).rejects.toThrow();
		await expect(
			t.mutation(api.scenes.save, {
				threadId,
				expectedRevision: 1,
				operationId: crypto.randomUUID(),
				scene: "taken",
			}),
		).rejects.toThrow();
		expect(await load(ada, threadId)).toEqual({
			revision: 1,
			scene: "private",
		});
	});

	test("the same operation id in two learners' lessons stays apart", async () => {
		const { t, ada, threadId } = await setup();
		const { as: ben } = await signIn(t, "ben@example.test");
		const bens = await lessonFor(ben);
		const id = crypto.randomUUID();
		await save(ada, threadId, 0, "ada's", id);
		await save(ben, bens, 0, "ben's", id);
		expect((await load(ada, threadId))?.scene).toBe("ada's");
		expect((await load(ben, bens))?.scene).toBe("ben's");
	});
});

describe("limits", () => {
	test("counts a scene in UTF-8 bytes", async () => {
		const { ada, threadId } = await setup();
		const full = "é".repeat(limits.sceneBytes / 2);
		await expect(save(ada, threadId, 0, `${full}a`)).rejects.toThrow(
			"A scene is 1 to",
		);
		await expect(save(ada, threadId, 0, "")).rejects.toThrow("A scene is 1 to");
		expect((await save(ada, threadId, 0, full)).conflict).toBe(false);
		expect((await load(ada, threadId))?.scene).toBe(full);
	});

	test("refuses malformed revisions and operation ids", async () => {
		const { t, ada, threadId } = await setup();
		for (const revision of [-1, 0.5, Number.NaN]) {
			await expect(save(ada, threadId, revision, "one")).rejects.toThrow(
				"An expected revision",
			);
		}
		for (const id of ["", "short", "has spaces in it", "x".repeat(65)]) {
			await expect(save(ada, threadId, 0, "one", id)).rejects.toThrow(
				"An operation id",
			);
		}
		expect(await rows(t)).toHaveLength(0);
	});

	test("keeps the newest checkpoints, and a retry of a deleted one saves nothing", async () => {
		const { t, ada, threadId } = await setup();
		const id = crypto.randomUUID();
		await save(ada, threadId, 0, "scene 1", id);
		const last = limits.checkpoints + 2;
		for (let n = 1; n < last; n++) {
			await save(ada, threadId, n, `scene ${n + 1}`);
		}
		const kept = (await rows(t)).map((r) => r.revision);
		expect(kept).toHaveLength(limits.checkpoints);
		expect(Math.min(...kept)).toBe(3);
		expect(await save(ada, threadId, 0, "scene 1", id)).toEqual({
			revision: last,
			conflict: true,
		});
		expect((await load(ada, threadId))?.scene).toBe(`scene ${last}`);
	});
});
