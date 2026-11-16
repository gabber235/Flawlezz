import { afterEach, describe, expect, test } from "bun:test";
import { fauxAssistantMessage } from "@earendil-works/pi-ai/providers/faux";
import type { ConversationEvent, SetupEvent } from "@flawlezz/protocol";
import { startServer, type RunningServer } from "./server.ts";
import { defined, testEngine } from "./test-support.ts";

const token = "test-token";
const origin = "tauri://localhost";
let server: RunningServer | undefined;

afterEach(() => server?.stop());

async function start(
	responses = [fauxAssistantMessage("Hi from the tutor.")],
	tokensPerSecond?: number,
) {
	const { engine } = await testEngine({
		responses,
		fauxOptions: tokensPerSecond ? { tokensPerSecond } : {},
	});
	server = startServer({ engine, token, allowedOrigins: [origin], port: 0 });
	return `http://127.0.0.1:${server.port}`;
}

const auth = { authorization: `Bearer ${token}` };

type StreamEvent = ConversationEvent | SetupEvent;

/** Reads server-sent events from a response until an event of type `until` arrived. */
async function readEventsUntil(
	response: Response,
	until: StreamEvent["type"],
): Promise<StreamEvent[]> {
	const reader = defined(response.body)
		.pipeThrough(new TextDecoderStream())
		.getReader();
	const events: StreamEvent[] = [];
	let buffer = "";
	while (!events.some((event) => event.type === until)) {
		// biome-ignore lint/performance/noAwaitInLoops: a stream gives its chunks one after another.
		const { value, done } = await reader.read();
		if (done) {
			break;
		}
		buffer += value;
		for (
			let end = buffer.indexOf("\n\n");
			end >= 0;
			end = buffer.indexOf("\n\n")
		) {
			const data = buffer
				.slice(0, end)
				.split("\n")
				.filter((l) => l.startsWith("data: "))
				.map((l) => l.slice(6))
				.join("\n");
			buffer = buffer.slice(end + 2);
			if (data) {
				events.push(JSON.parse(data));
			}
		}
	}
	await reader.cancel();
	return events;
}

describe("server", () => {
	test("refuses requests without the token", async () => {
		const base = await start();

		expect((await fetch(`${base}/conversations/main/events`)).status).toBe(401);
		expect(
			(await fetch(`${base}/commands`, { method: "POST", body: "{}" })).status,
		).toBe(401);
		expect(
			(
				await fetch(`${base}/conversations/main/events`, {
					headers: { authorization: "Bearer wrong" },
				})
			).status,
		).toBe(401);
	});

	test("streams a snapshot first, then the reply to a command", async () => {
		const base = await start();
		const stream = await fetch(`${base}/conversations/main/events`, {
			headers: auth,
		});
		expect(stream.headers.get("content-type")).toStartWith("text/event-stream");

		const command = await fetch(`${base}/commands`, {
			method: "POST",
			headers: auth,
			body: JSON.stringify({ type: "say", conversationId: "main", text: "hi" }),
		});
		expect(command.status).toBe(200);

		const types = (await readEventsUntil(stream, "message-completed")).map(
			(e) => e.type,
		);
		expect(types.slice(0, 3)).toEqual([
			"snapshot",
			"message-added",
			"message-added",
		]);
		expect(types).toContain("text-appended");
		expect(types.at(-1)).toBe("message-completed");
	});

	test("a command from the phone says so, and the tutor hears it", async () => {
		const { engine, contexts } = await testEngine({
			responses: [fauxAssistantMessage("Short one.")],
		});
		server = startServer({ engine, token, allowedOrigins: [origin], port: 0 });
		const base = `http://127.0.0.1:${server.port}`;
		const stream = await fetch(`${base}/conversations/main/events`, {
			headers: auth,
		});

		const say = JSON.stringify({
			type: "say",
			conversationId: "main",
			text: "hi",
		});
		expect(
			(
				await fetch(`${base}/commands`, {
					method: "POST",
					headers: { ...auth, "x-flawlezz-device": "phone" },
					body: say,
				})
			).status,
		).toBe(200);
		await readEventsUntil(stream, "message-completed");
		expect(defined(contexts[0]).systemPrompt).toContain("on their phone");
	});

	test("event streams take the token in the address, because EventSource cannot send headers", async () => {
		const base = await start();

		const stream = await fetch(`${base}/setup/events?token=${token}`);
		expect(stream.status).toBe(200);
		await stream.body?.cancel();
		expect((await fetch(`${base}/setup/events?token=wrong`)).status).toBe(401);
		const command = await fetch(`${base}/commands?token=${token}`, {
			method: "POST",
			body: JSON.stringify({ type: "cancel-sign-in" }),
		});
		expect(command.status).toBe(401);
	});

	test("streams the setup", async () => {
		const base = await start();
		const stream = await fetch(`${base}/setup/events`, { headers: auth });

		expect(await readEventsUntil(stream, "setup")).toEqual([
			expect.objectContaining({
				type: "setup",
				setup: expect.objectContaining({
					ai: expect.objectContaining({
						model: {
							provider: "openrouter",
							id: "tutor",
							name: "Test Tutor",
							seesImages: true,
						},
					}),
				}),
			}),
		]);
	});

	test("runs setup commands", async () => {
		const base = await start();
		const response = await fetch(`${base}/commands`, {
			method: "POST",
			headers: auth,
			body: JSON.stringify({ type: "answer-sign-in", text: "sk" }),
		});

		expect(response.status).toBe(409);
		expect(await response.json()).toMatchObject({
			error: { code: "nothing-to-answer" },
		});
	});

	test("rejects a malformed command with a reason", async () => {
		const base = await start();
		const response = await fetch(`${base}/commands`, {
			method: "POST",
			headers: auth,
			body: JSON.stringify({ type: "say", conversationId: "main" }),
		});

		expect(response.status).toBe(400);
		expect(await response.json()).toMatchObject({
			error: { code: "invalid-command" },
		});
	});

	test("rejects invalid JSON with a reason", async () => {
		const base = await start();
		const response = await fetch(`${base}/commands`, {
			method: "POST",
			headers: auth,
			body: "{nope",
		});

		expect(response.status).toBe(400);
	});

	test("answers 404 for an unknown conversation stream", async () => {
		const base = await start();

		expect(
			(await fetch(`${base}/conversations/nope/events`, { headers: auth }))
				.status,
		).toBe(404);
	});

	test("answers 409 when the tutor is busy", async () => {
		const base = await start(
			[fauxAssistantMessage("a slow and long reply")],
			2,
		);
		const body = JSON.stringify({
			type: "say",
			conversationId: "main",
			text: "hi",
		});

		await fetch(`${base}/commands`, { method: "POST", headers: auth, body });
		const second = await fetch(`${base}/commands`, {
			method: "POST",
			headers: auth,
			body,
		});

		expect(second.status).toBe(409);
	});

	test("allows the app's own origin and nobody else's", async () => {
		const base = await start();
		const preflight = (from: string) =>
			fetch(`${base}/commands`, {
				method: "OPTIONS",
				headers: {
					origin: from,
					"access-control-request-method": "POST",
					"access-control-request-headers": "authorization, content-type",
				},
			});

		const allowed = await preflight(origin);
		expect(allowed.status).toBe(204);
		expect(allowed.headers.get("access-control-allow-origin")).toBe(origin);
		expect(allowed.headers.get("access-control-allow-headers")).toContain(
			"authorization",
		);

		const other = await preflight("https://evil.example");
		expect(other.headers.get("access-control-allow-origin")).toBeNull();
	});

	test("takes a dropped file and streams the library", async () => {
		const base = await start();
		const upload = (
			name: string,
			body: BodyInit,
			headers: Record<string, string> = {},
		) =>
			fetch(`${base}/materials?conversation=main`, {
				method: "POST",
				headers: {
					...auth,
					"x-file-name": encodeURIComponent(name),
					"content-type": "text/plain",
					...headers,
				},
				body,
			});

		const added = await upload(
			"Notes über tests.txt",
			"Unit tests test one unit.",
		);
		expect(added.status).toBe(200);
		const { material } = (await added.json()) as { material: string };

		const stream = await fetch(`${base}/library/events`, { headers: auth });
		const [event] = (await readEventsUntil(
			stream,
			"library" as never,
		)) as unknown as {
			library: { materials: { id: string; name: string }[] };
		}[];
		expect(defined(event).library.materials).toEqual([
			expect.objectContaining({ id: material, name: "Notes über tests.txt" }),
		]);

		expect(
			(await upload("song.mp3", "x", { "content-type": "audio/mpeg" })).status,
		).toBe(422);
		expect((await upload("empty.txt", "")).status).toBe(400);
		expect(
			(
				await fetch(`${base}/materials?conversation=main`, {
					method: "POST",
					headers: auth,
					body: "x",
				})
			).status,
		).toBe(400);
		expect(
			(
				await fetch(`${base}/materials?conversation=nope`, {
					method: "POST",
					headers: { ...auth, "x-file-name": "a.txt" },
					body: "x",
				})
			).status,
		).toBe(404);
	});
});
