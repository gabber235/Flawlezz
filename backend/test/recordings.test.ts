import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import process from "node:process";
import { api, internal } from "../convex/_generated/api.js";
import { withoutSound } from "../convex/logs.ts";
import { recordingLimits, recordingType } from "../convex/recordings.ts";
import { scriptedPrompts } from "../convex/scripted.ts";
import { signIn, testBackend } from "./setup.ts";

type Learner = Awaited<ReturnType<typeof signIn>>["as"];
type Backend = Awaited<ReturnType<typeof testBackend>>;

/** `seconds` of silence as the app sends it: 16 kHz mono WAV. */
const wav = (seconds = 0.5) => {
	const bytes = new Uint8Array(44 + seconds * 32_000);
	bytes.set(new TextEncoder().encode("RIFF"), 0);
	bytes.set(new TextEncoder().encode("WAVE"), 8);
	return bytes;
};

const post = (
	to: Pick<Learner, "fetch">,
	path: string,
	body: Uint8Array<ArrayBuffer>,
	headers: Record<string, string> = {},
) => to.fetch(path, { method: "POST", body, headers });

const record = async (to: Learner) =>
	(await (await post(to, "/recordings", wav())).json()).recording;

const settle = async (t: Backend) => {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
};

const lastPrompt = () => JSON.stringify(scriptedPrompts.at(-1));

const settings = ["TUTOR_SCRIPT", "TUTOR_MODEL", "WEB_ORIGINS"] as const;
beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	scriptedPrompts.length = 0;
});
afterEach(() => {
	for (const name of settings) delete process.env[name];
});

describe("recordings", () => {
	test("the tutor hears the newest answer only, and a log keeps no sound", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "The friction points up the ramp",
			recordings: [await record(ada), await record(ada)],
		});
		await settle(t);
		expect(lastPrompt().match(/"mediaType":"audio\/wav"/g)).toHaveLength(2);
		expect(lastPrompt()).toContain("The friction points up the ramp");

		await ada.mutation(api.lessons.send, { threadId, text: "And typed" });
		await settle(t);
		expect(lastPrompt()).toContain("The friction points up the ramp");
		expect(lastPrompt()).not.toContain("audio/");

		const { page } = await ada.query(api.lessons.messages, {
			threadId,
			paginationOpts: { numItems: 20, cursor: null },
		});
		expect(page[0]?.text).toBe("The friction points up the ramp");
	});

	test("the tutor hears the parts of an answer in the order they were said", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const sent = async (seconds: number) =>
			(await (await post(ada, "/recordings", wav(seconds))).json()).recording;
		// The short second part was uploaded before the long first one.
		const second = await sent(1);
		const first = await sent(2);
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "Up the ramp, because it slides",
			recordings: [first, second],
		});
		await settle(t);
		const { turn, userId } =
			(await t.run((ctx) => ctx.db.query("recordings").first())) ?? {};
		const heard = await t.query(internal.recordings.ofTurn, {
			userId: userId ?? "",
			turn: turn ?? "",
		});
		const sizes = await t.run((ctx) =>
			Promise.all(
				heard.map(async ({ file }) => (await ctx.storage.get(file))?.size),
			),
		);
		expect(sizes).toEqual([wav(2).length, wav(1).length]);
	});

	test("a model that cannot hear gets the words", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const threadId = await ada.mutation(api.lessons.start, {
			provider: "anthropic",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "Up the ramp",
			recordings: [await record(ada)],
		});
		await settle(t);
		expect(lastPrompt()).toContain("Up the ramp");
		expect(lastPrompt()).not.toContain("audio/");
		expect(await ada.query(api.hearing.about, { payer: "anthropic" })).toEqual({
			hears: false,
			written: false,
		});
		expect(await ada.query(api.hearing.about, { payer: "trial" })).toEqual({
			hears: true,
			written: true,
		});
	});

	test("nobody can play someone else's recording to their tutor", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { as: bob } = await signIn(t, "bob@example.test");
		const recording = await record(ada);
		const threadId = await bob.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await bob.mutation(api.lessons.send, {
			threadId,
			text: "What did they say?",
			recordings: [recording],
		});
		await settle(t);
		expect(lastPrompt()).not.toContain("audio/");
	});

	test("a recording is gone within minutes, and an answer goes on without it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const recording = await record(ada);
		const [drop] = await t.run((ctx) =>
			ctx.db.system.query("_scheduled_functions").collect(),
		);
		expect(drop?.name).toContain("recordings");
		// From the job's own time: convex-test's clock can run a millisecond ahead of Date.now().
		expect((drop?.scheduledTime ?? 0) - (drop?._creationTime ?? 0)).toBeCloseTo(
			recordingLimits.lifetime,
			0,
		);
		await t.mutation(internal.recordings.drop, { id: recording });
		expect(
			await t.run((ctx) => ctx.db.system.query("_storage").collect()),
		).toHaveLength(0);

		const threadId = await ada.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await ada.mutation(api.lessons.send, {
			threadId,
			text: "Still said",
			recordings: [recording],
		});
		await settle(t);
		expect(lastPrompt()).toContain("Still said");
	});

	test("only sound from someone signed in is taken, and not too much", async () => {
		const t = await testBackend();
		expect((await post(t, "/recordings", wav())).status).toBe(401);
		const { as: ada } = await signIn(t, "ada@example.test");
		const text = new TextEncoder().encode("just some words");
		expect((await post(ada, "/recordings", text)).status).toBe(415);
		const huge = new Uint8Array(recordingLimits.bytes + 1);
		expect((await post(ada, "/recordings", huge)).status).toBe(413);
		for (let i = 0; i < recordingLimits.unsent; i++) await record(ada);
		expect((await post(ada, "/recordings", wav())).status).toBe(429);
	});

	test("the sounds browsers and Macs make are recognized", () => {
		const bytes = (text: string) => new TextEncoder().encode(text);
		expect(recordingType(bytes("RIFF....WAVEfmt "))).toBe("audio/wav");
		expect(recordingType(bytes("....ftypisom"))).toBe("audio/mp4");
		expect(recordingType(bytes("OggS...."))).toBe("audio/ogg");
		expect(recordingType(bytes("RIFF....WEBP"))).toBeNull();
	});

	test("a log says that there was a recording, without the sound", () => {
		const call = {
			body: {
				content: [
					{ type: "text", text: "Up" },
					{ type: "input_audio", input_audio: { data: "c291bmQ=" } },
				],
			},
			// As OpenAI's own API takes it.
			input: [
				{ type: "input_audio", audio_url: "data:audio/mp4;base64,c291bmQ=" },
			],
			messages: [{ type: "file", mediaType: "audio/mp4", data: "c291bmQ=" }],
		};
		const log = JSON.stringify(call, withoutSound);
		expect(log).toContain("Up");
		expect(log).not.toContain("c291bmQ=");
	});
});

describe("live words", () => {
	test("a piece of speech comes back as text for whoever can pay", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const heard = await post(ada, "/hearing?payer=openrouter", wav(2));
		expect(await heard.json()).toEqual({ text: "2.0 seconds of speech" });
		expect((await post(t, "/hearing?payer=openrouter", wav())).status).toBe(
			401,
		);
		expect((await post(ada, "/hearing?payer=nobody", wav())).status).toBe(400);
		const trial = await post(ada, "/hearing?payer=trial", wav());
		expect(trial.status).toBe(402);
		expect(await trial.json()).toEqual({ error: "You have no trial" });
	});
});

describe("the app in a browser", () => {
	const ask = (t: Backend, path: string, origin: string) =>
		t.fetch(path, { method: "OPTIONS", headers: { origin } });

	test("only its own address may call", async () => {
		process.env.WEB_ORIGINS = "https://learn.example.test/, http://localhost:1";
		const t = await testBackend();
		for (const path of ["/recordings", "/hearing", "/pictures"]) {
			const mine = await ask(t, path, "https://learn.example.test");
			expect(mine.headers.get("access-control-allow-origin")).toBe(
				"https://learn.example.test",
			);
			const other = await ask(t, path, "https://evil.example.test");
			expect(other.headers.has("access-control-allow-origin")).toBe(false);
		}
		// Why it was refused has to reach the page too.
		const refused = await post(t, "/recordings", wav(), {
			origin: "https://learn.example.test",
		});
		expect(refused.status).toBe(401);
		expect(refused.headers.get("access-control-allow-origin")).toBe(
			"https://learn.example.test",
		);
	});
});
