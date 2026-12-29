import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import process from "node:process";
import { api, internal } from "../convex/_generated/api.js";
import { pictureLimits, pictureType } from "../convex/pictures.ts";
import { scriptedPrompts, scriptedReply } from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

const page = { numItems: 20, cursor: null };
const jpeg = Uint8Array.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);

const realFetch = globalThis.fetch;

type Learner = Awaited<ReturnType<typeof signIn>>["as"];

const post = (to: Pick<Learner, "fetch">, body: Uint8Array<ArrayBuffer>) =>
	to.fetch("/pictures", { method: "POST", body });

const upload = async (to: Learner) => (await post(to, jpeg)).json();
const uploaded = async (to: Learner) => (await upload(to)).picture;

const settle = async (t: Awaited<ReturnType<typeof testBackend>>) => {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
};

beforeEach(() => {
	process.env.KEYS_SECRET = btoa(
		String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32))),
	);
	process.env.TUTOR_SCRIPT = "1";
	scriptedPrompts.length = 0;
	// The scripted model takes no links, so the Agent fetches a picture from storage, which has
	// no address in a test.
	globalThis.fetch = Object.assign(
		async (url: RequestInfo | URL) => {
			expect(String(url)).toContain("/api/storage/");
			return new Response(jpeg, { headers: { "content-type": "image/jpeg" } });
		},
		{ preconnect: realFetch.preconnect },
	);
});

afterEach(() => {
	globalThis.fetch = realFetch;
});

describe("pictures", () => {
	test("the tutor sees a picture with the learner's words, and so do they", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		const { picture, url } = await upload(ada);
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "What is going on here?",
			picture,
		});
		await settle(t);

		const { page: messages } = await ada.query(api.lessons.messages, {
			threadId,
			paginationOpts: page,
		});
		const [said, answer] = messages;
		expect(said?.text).toBe("What is going on here?");
		// The app knows its own message by this address.
		expect(said?.picture).toBe(url);
		expect(answer?.text).toBe(scriptedReply);
		expect(answer).not.toHaveProperty("picture");

		const prompt = JSON.stringify(scriptedPrompts.at(-1));
		expect(prompt).toContain("What is going on here?");
		expect(prompt).toContain('"mediaType":"image');
	});

	test("a picture needs no words, in a lesson and at home", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await ada.action(api.keys.save, {
			provider: "anthropic",
			key: "sk-ant-api03-ada-own-key",
		});
		const { threadId } = await ada.mutation(api.home.open, {
			visitKey: "visit-key-1",
			provider: "anthropic",
		});
		await settle(t);
		await ada.mutation(api.home.send, {
			threadId,
			text: " ",
			picture: await uploaded(ada),
		});
		await settle(t);
		const { page: messages } = await ada.query(api.home.messages, {
			threadId,
			paginationOpts: page,
		});
		const said = messages.find((m: { role: string }) => m.role === "user");
		expect(said?.text).toBe("");
		expect(said?.picture).toStartWith("https://");
		await expect(
			ada.mutation(api.home.send, { threadId, text: " " }),
		).rejects.toThrow("Say something first");
	});

	test("a picture stays with its owner and its conversation", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bob } = await signIn(t, "bob@example.test");
		const picture = await uploaded(ada);
		const start = (who: Learner) =>
			who.mutation(api.lessons.start, { provider: "anthropic" });
		const [mine, another, his] = [
			await start(ada),
			await start(ada),
			await start(bob),
		];
		const send = (who: Learner, threadId: string) =>
			who.mutation(api.lessons.send, { threadId, text: "Look", picture });

		await expect(send(bob, his)).rejects.toThrow("This picture is gone");
		await send(ada, mine);
		await expect(send(ada, another)).rejects.toThrow("This picture is gone");
	});

	test("sending a picture again after a lost answer finds the same message", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		const said = { threadId, text: "Look", picture: await uploaded(ada) };
		const first = await ada.mutation(api.lessons.send, said);
		expect(await ada.mutation(api.lessons.send, said)).toBe(first);
		await settle(t);
		expect(await ada.mutation(api.lessons.send, said)).toBe(first);
		await settle(t);
		const { page: messages } = await ada.query(api.lessons.messages, {
			threadId,
			paginationOpts: page,
		});
		expect(messages.map((m: { role: string }) => m.role)).toEqual([
			"user",
			"assistant",
		]);
	});

	test("only a signed in learner uploads, and only a picture", async () => {
		const t = await testBackend();
		expect((await post(t, jpeg)).status).toBe(401);
		const { as: ada } = await signIn(t, "ada@example.test");
		const words = new TextEncoder().encode("<svg onload=alert(1)>");
		expect((await post(ada, words)).status).toBe(415);
		const huge = new Uint8Array(pictureLimits.bytes + 1);
		huge.set(jpeg);
		expect((await post(ada, huge)).status).toBe(413);
		expect(pictureType(jpeg)).toBe("image/jpeg");
	});

	test("unsent pictures are limited and swept, sent ones stay", async () => {
		const t = await testBackend();
		const { as: ada, userId } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "",
			picture: await uploaded(ada),
		});
		for (let i = 0; i < pictureLimits.unsent; i++) await uploaded(ada);
		expect((await post(ada, jpeg)).status).toBe(429);

		const count = () =>
			t.run(async (ctx) => ({
				rows: (await ctx.db.query("pictures").collect()).length,
				files: (await ctx.db.system.query("_storage").collect()).filter(
					(f) => f.contentType === "image/jpeg",
				).length,
			}));
		const all = pictureLimits.unsent + 1;
		expect(await count()).toEqual({ rows: all, files: all });
		await t.mutation(internal.pictures.sweep, {});
		expect((await count()).rows).toBe(all);

		const now = Date.now;
		Date.now = () => now() + 25 * 60 * 60 * 1000;
		try {
			await t.mutation(internal.pictures.sweep, {});
		} finally {
			Date.now = now;
		}
		expect((await count()).rows).toBe(1);
		await t.mutation(internal.pictures.forget, { userId });
		expect((await count()).rows).toBe(0);
	});
});
