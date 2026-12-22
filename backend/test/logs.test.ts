import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { api, internal } from "../convex/_generated/api.js";
import { scriptedReply } from "../convex/tutor.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

const realFetch = globalThis.fetch;
/** The requests the backend sent to R2, which answers as a bucket would. */
let r2: { method: string; url: string; body: string }[];
let bucket: Map<string, string>;

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	process.env.R2_ENDPOINT = "https://r2.example.test";
	process.env.R2_BUCKET = "logs-bucket";
	process.env.R2_ACCESS_KEY_ID = "test-access";
	process.env.R2_SECRET_ACCESS_KEY = "test-secret";
	delete process.env.LOGS_LIVE_DAYS;
	r2 = [];
	bucket = new Map();
	globalThis.fetch = (async (input: Request) => {
		const url = new URL(input.url);
		const body = await input.text();
		r2.push({ method: input.method, url: input.url, body });
		const key = url.pathname.replace("/logs-bucket/", "");
		if (input.method === "PUT") bucket.set(key, body);
		if (input.method === "DELETE") bucket.delete(key);
		if (input.method === "GET") {
			const prefix = url.searchParams.get("prefix") ?? "";
			const keys = [...bucket.keys()].filter((k) => k.startsWith(prefix));
			return new Response(
				`<ListBucketResult>${keys.map((k) => `<Contents><Key>${k}</Key></Contents>`).join("")}<IsTruncated>false</IsTruncated></ListBucketResult>`,
			);
		}
		return new Response(null, { status: 200 });
	}) as typeof fetch;
});

afterEach(() => {
	globalThis.fetch = realFetch;
});

async function lessonTurn(t: Backend, as: Learner, text: string) {
	const threadId = await as.mutation(api.lessons.start, {
		provider: "openrouter",
	});
	await as.mutation(api.lessons.send, { threadId, text });
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
	return threadId;
}

const logsOf = (t: Backend, userId: string) =>
	t.run((ctx) =>
		ctx.db
			.query("logs")
			.withIndex("by_user", (q) => q.eq("userId", userId))
			.collect(),
	);

describe("logs", () => {
	test("each model call is logged with what was sent and received", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const threadId = await lessonTurn(t, ada.as, "How do routers forget?");

		const [log, ...more] = await logsOf(t, ada.userId);
		expect(more).toEqual([]);
		expect(log).toMatchObject({ userId: ada.userId, threadId });
		const record = await t.run(async (ctx) =>
			JSON.parse(await (await ctx.storage.get(log!.file))!.text()),
		);
		// The scripted model sends no HTTP body; a live lesson's log carries the full prompt.
		expect(record).toMatchObject({
			provider: "mock-provider",
			promptMessageId: expect.any(String),
			request: { body: {} },
		});
		expect(JSON.stringify(record.response.messages)).toContain(scriptedReply);
		expect(record.usage).toBeObject();
	});

	test("a learner who opted out is not logged", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		expect(await ada.as.query(api.logs.kept, {})).toBe(true);
		await ada.as.mutation(api.logs.keep, { on: false });
		expect(await ada.as.query(api.logs.kept, {})).toBe(false);
		await lessonTurn(t, ada.as, "Not for the logs");
		expect(await logsOf(t, ada.userId)).toEqual([]);

		await ada.as.mutation(api.logs.keep, { on: true });
		await lessonTurn(t, ada.as, "Back in the logs");
		expect(await logsOf(t, ada.userId)).toHaveLength(1);
		await expect(t.query(api.logs.kept, {})).rejects.toThrow("Sign in first");
	});

	test("the archive moves old logs to R2 and leaves recent ones", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await lessonTurn(t, ada.as, "An old lesson");

		await t.action(internal.logs.archive, {});
		expect(r2).toEqual([]);
		expect(await logsOf(t, ada.userId)).toHaveLength(1);

		process.env.LOGS_LIVE_DAYS = "0";
		const [log] = await logsOf(t, ada.userId);
		const record = await t.run(async (ctx) =>
			(await ctx.storage.get(log!.file))!.text(),
		);
		await t.action(internal.logs.archive, {});
		const day = new Date(log!._creationTime).toISOString().slice(0, 10);
		expect([...bucket]).toEqual([
			[`logs/${ada.userId}/${day}/${log!._id}.json`, record],
		]);
		expect(r2[0]?.url).toStartWith("https://r2.example.test/logs-bucket/");
		expect(await logsOf(t, ada.userId)).toEqual([]);
		expect(await t.run(async (ctx) => ctx.storage.get(log!.file))).toBeNull();
	});

	test("a failed upload keeps the log for the next night", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		await lessonTurn(t, ada.as, "An old lesson");
		process.env.LOGS_LIVE_DAYS = "0";
		globalThis.fetch = (async () =>
			new Response(null, { status: 403 })) as unknown as typeof fetch;

		await expect(t.action(internal.logs.archive, {})).rejects.toThrow("403");
		expect(await logsOf(t, ada.userId)).toHaveLength(1);
	});

	test("forgetting an account deletes its logs here and in R2", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const bo = await signIn(t, "bo@example.test");
		await lessonTurn(t, ada.as, "Archived");
		await lessonTurn(t, bo.as, "Bo's lesson");
		process.env.LOGS_LIVE_DAYS = "0";
		await t.action(internal.logs.archive, {});
		delete process.env.LOGS_LIVE_DAYS;
		await lessonTurn(t, ada.as, "Still live");
		await lessonTurn(t, bo.as, "Bo's live lesson");

		await t.action(internal.logs.forget, { userId: ada.userId });
		expect(await logsOf(t, ada.userId)).toEqual([]);
		expect([...bucket.keys()]).toEqual([
			expect.stringMatching(new RegExp(`^logs/${bo.userId}/`)),
		]);
		expect(await logsOf(t, bo.userId)).toHaveLength(1);
	});
});
