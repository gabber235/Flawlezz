import { beforeEach, describe, expect, test } from "bun:test";
import type { FunctionReturnType } from "convex/server";
import { api } from "../convex/_generated/api.js";
import { previewOf } from "../convex/lessons.ts";
import { scriptedReply } from "../convex/tutor.ts";
import { signIn, testBackend } from "./setup.ts";

const page = { numItems: 20, cursor: null };

beforeEach(() => {
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	delete process.env.TUTOR_SCRIPT;
});

describe("lessons", () => {
	test("a lesson needs a connected model", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await expect(
			ada.mutation(api.lessons.start, { provider: "anthropic" }),
		).rejects.toThrow("Connect a model first");

		await ada.action(api.keys.save, {
			provider: "anthropic",
			key: "sk-ant-api03-ada-own-key",
		});
		expect(
			await ada.mutation(api.lessons.start, { provider: "anthropic" }),
		).toBeString();
	});

	test("the tutor's reply is saved after the learner's message", async () => {
		process.env.TUTOR_SCRIPT = "1";
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});

		await ada.mutation(api.lessons.send, {
			threadId,
			text: "I want to understand how routers forget",
		});
		// The reply job is scheduled at once; the scripted model streams on real timers.
		await Bun.sleep(10);
		await t.finishInProgressScheduledFunctions();

		const { page: messages } = await ada.query(api.lessons.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(
			messages.map((m: { role: string; text: string }) => [m.role, m.text]),
		).toEqual([
			["user", "I want to understand how routers forget"],
			["assistant", scriptedReply],
		]);
	});

	test("nobody reads or writes someone else's lesson", async () => {
		process.env.TUTOR_SCRIPT = "1";
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const { as: bo } = await signIn(t, "bo@example.test");
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openai",
		});

		await expect(
			bo.query(api.lessons.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("not yours");
		await expect(
			bo.mutation(api.lessons.send, { threadId, text: "hello" }),
		).rejects.toThrow("not yours");
		await expect(
			t.mutation(api.lessons.send, { threadId, text: "hello" }),
		).rejects.toThrow("Sign in first");
		await ada.signOut();
		await expect(
			ada.as.query(api.lessons.messages, { threadId, paginationOpts: page }),
		).rejects.toThrow("Sign in first");
	});

	test("a learner finishes a lesson and can open it again", async () => {
		process.env.TUTOR_SCRIPT = "1";
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bo } = await signIn(t, "bo@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		const finished = async () =>
			(await ada.query(api.lessons.list, { paginationOpts: page })).page.map(
				(l) => l.finished,
			);
		await ada.mutation(api.lessons.send, { threadId, text: "Routers" });
		expect(await finished()).toEqual([false]);

		await expect(bo.mutation(api.lessons.finish, { threadId })).rejects.toThrow(
			"not yours",
		);
		await ada.mutation(api.lessons.finish, { threadId });
		await ada.mutation(api.lessons.finish, { threadId });
		expect(await finished()).toEqual([true]);

		await ada.mutation(api.lessons.send, { threadId, text: "One more" });
		expect(await finished()).toEqual([false]);
	});

	describe("list", () => {
		type Backend = Awaited<ReturnType<typeof testBackend>>;
		type Learner = Awaited<ReturnType<typeof signIn>>["as"];

		/** Starts a lesson and, unless `words` is null, says them in it. */
		async function lesson(
			as: Learner,
			words: string | null,
			provider: "anthropic" | "trial" = "anthropic",
		) {
			const threadId = await as.mutation(api.lessons.start, { provider });
			if (words !== null) {
				await as.mutation(api.lessons.send, { threadId, text: words });
				// Each send gets its own millisecond, so the order under test is real.
				await Bun.sleep(2);
			}
			return threadId;
		}

		/** Makes lessons look like rows written before lastActivityAt and preview existed. */
		async function legacy(t: Backend, threadIds: string[]) {
			await t.run(async (ctx) => {
				for (const threadId of threadIds) {
					const row = await ctx.db
						.query("lessons")
						.withIndex("by_thread", (q) => q.eq("threadId", threadId))
						.unique();
					if (!row) throw new Error(`No lesson ${threadId}`);
					await ctx.db.patch(row._id, {
						lastActivityAt: undefined,
						preview: undefined,
					});
				}
			});
		}

		/** Lets the scheduled replies finish so none outlive the test. */
		async function settle(t: Backend) {
			await Bun.sleep(10);
			await t.finishInProgressScheduledFunctions();
		}

		test("lists the learner's lessons by last learner activity, without empty starts", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const routers = await lesson(ada, "How do routers forget routes?");
			await lesson(ada, null);
			const tcp = await lesson(ada, "Explain the TCP handshake");
			// Speaking again in an older lesson moves it to the top.
			await ada.mutation(api.lessons.send, {
				threadId: routers,
				text: "And what about   OSPF\n timers?",
			});
			await settle(t);

			const { page: lessons, isDone } = await ada.query(api.lessons.list, {
				paginationOpts: page,
			});
			expect(isDone).toBe(true);
			expect(lessons.map((l) => [l.threadId, l.provider, l.preview])).toEqual([
				[routers, "anthropic", "How do routers forget routes?"],
				[tcp, "anthropic", "Explain the TCP handshake"],
			]);
			expect(lessons[0]?.lastActivityAt).toBeGreaterThan(
				lessons[1]?.lastActivityAt ?? Number.POSITIVE_INFINITY,
			);
		});

		test("a trial lesson is listed as trial", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada, userId } = await signIn(t, "ada@example.test");
			await t.run(async (ctx) => {
				const inviteId = await ctx.db.insert("invites", {
					codeHash: "x",
					budgetUsd: 5,
					days: 7,
					createdBy: "admin",
				});
				await ctx.db.insert("trials", {
					userId,
					inviteId,
					budgetUsd: 5,
					spentUsd: 0,
					endsAt: Date.now() + 86_400_000,
				});
			});
			const threadId = await lesson(ada, "Subnetting, please", "trial");
			await settle(t);

			const { page: lessons } = await ada.query(api.lessons.list, {
				paginationOpts: page,
			});
			expect(lessons.map((l) => [l.threadId, l.provider])).toEqual([
				[threadId, "trial"],
			]);
		});

		test("nobody lists someone else's lessons", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const bo = await signIn(t, "bo@example.test");
			await lesson(ada, "Ada's lesson");
			const bos = await lesson(bo.as, "Bo's lesson");
			await settle(t);

			const { page: lessons } = await bo.as.query(api.lessons.list, {
				paginationOpts: page,
			});
			expect(lessons.map((l) => l.threadId)).toEqual([bos]);
			await expect(
				t.query(api.lessons.list, { paginationOpts: page }),
			).rejects.toThrow("Sign in first");
			await bo.signOut();
			await expect(
				bo.as.query(api.lessons.list, { paginationOpts: page }),
			).rejects.toThrow("Sign in first");
		});

		test("pages through every lesson once, in order", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const started: string[] = [];
			for (let i = 0; i < 5; i++) {
				started.push(await lesson(ada, `Lesson ${i}`));
			}
			await settle(t);

			const seen: string[] = [];
			let cursor: string | null = null;
			let done = false;
			while (!done) {
				const result: FunctionReturnType<typeof api.lessons.list> =
					await ada.query(api.lessons.list, {
						paginationOpts: { numItems: 2, cursor },
					});
				expect(result.page.length).toBeLessThanOrEqual(2);
				seen.push(...result.page.map((l) => l.threadId));
				cursor = result.continueCursor;
				done = result.isDone;
			}
			expect(seen).toEqual(started.toReversed());
		});

		test("lessons from before activity was kept come last, read from their thread", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const older = await lesson(ada, "An older lesson");
			const old = await lesson(ada, "An old lesson");
			const oldEmpty = await lesson(ada, null);
			await settle(t);
			await legacy(t, [older, old, oldEmpty]);
			const sentAt = Date.now();
			const fresh = await lesson(ada, "A lesson from today");
			await settle(t);

			const { page: lessons } = await ada.query(api.lessons.list, {
				paginationOpts: page,
			});
			expect(lessons.map((l) => [l.threadId, l.preview])).toEqual([
				[fresh, "A lesson from today"],
				[old, "An old lesson"],
				[older, "An older lesson"],
			]);
			for (const l of lessons.slice(1)) {
				expect(l.lastActivityAt).toBeGreaterThan(0);
				expect(l.lastActivityAt).toBeLessThanOrEqual(sentAt);
			}
		});

		test("speaking in an old lesson keeps its first words as the preview", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const old = await lesson(ada, "How does BGP pick a path?");
			await settle(t);
			await legacy(t, [old]);
			const fresh = await lesson(ada, "A lesson from today");
			await ada.mutation(api.lessons.send, { threadId: old, text: "yes" });
			await settle(t);

			const { page: lessons } = await ada.query(api.lessons.list, {
				paginationOpts: page,
			});
			expect(lessons.map((l) => [l.threadId, l.preview])).toEqual([
				[old, "How does BGP pick a path?"],
				[fresh, "A lesson from today"],
			]);
		});

		test("an empty start between pages leaves an empty page, then the old lesson", async () => {
			process.env.TUTOR_SCRIPT = "1";
			const t = await testBackend();
			const { as: ada } = await signIn(t, "ada@example.test");
			const old = await lesson(ada, "An old lesson");
			await settle(t);
			await legacy(t, [old]);
			// Newer than the old lesson, so it is read first among rows without activity.
			await lesson(ada, null);
			const fresh = await lesson(ada, "A lesson from today");
			await settle(t);

			const pages: { threadIds: string[]; isDone: boolean }[] = [];
			let cursor: string | null = null;
			let done = false;
			while (!done) {
				const result: FunctionReturnType<typeof api.lessons.list> =
					await ada.query(api.lessons.list, {
						paginationOpts: { numItems: 1, cursor },
					});
				pages.push({
					threadIds: result.page.map((l) => l.threadId),
					isDone: result.isDone,
				});
				cursor = result.continueCursor;
				done = result.isDone;
			}
			expect(pages.slice(0, 3)).toEqual([
				{ threadIds: [fresh], isDone: false },
				{ threadIds: [], isDone: false },
				{ threadIds: [old], isDone: expect.any(Boolean) },
			]);
			expect(pages.slice(3).flatMap((p) => p.threadIds)).toEqual([]);
		});

		test("a preview is one short line", () => {
			expect(previewOf("  two\n\nlines  ")).toBe("two lines");
			const long = previewOf(
				"I would like to understand exactly how a link state routing protocol floods its updates",
			);
			expect(Array.from(long).length).toBeLessThanOrEqual(80);
			expect(long).toEndWith("…");
			expect(long).not.toContain(" …");
		});

		test("a preview never splits a character outside the basic plane", () => {
			for (const offset of [0, 1]) {
				const text = `${"a".repeat(offset)}${"𝛑".repeat(100)}`;
				const cut = previewOf(text);
				expect(cut.isWellFormed()).toBe(true);
				expect(Array.from(cut).length).toBe(80);
				expect(cut).toEndWith("𝛑…");
			}
		});
	});
});
