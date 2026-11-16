import { timingSafeEqual } from "node:crypto";
import {
	conversationId,
	deviceFrom,
	parseCommand,
	type CommandErrorCode,
} from "@flawlezz/protocol";
import type { Engine } from "./engine.ts";

const keepaliveMs = 15_000;
const conversationEvents = /^\/conversations\/([^/]+)\/events$/;

/** The unsubscribe function of a stream with nothing to unsubscribe from. */
const nothingToStop = () => undefined;

/** Big enough for a long textbook PDF; anything larger is more likely a mistake. */
const maxMaterialBytes = 100 * 1024 * 1024;
const tooBig =
	"That file is over 100 MB. Split it into parts, such as one PDF per chapter.";
const statusFor: Record<CommandErrorCode, number> = {
	"invalid-command": 400,
	"unknown-conversation": 404,
	busy: 409,
	"not-connected": 409,
	"nothing-to-answer": 409,
	"nothing-queued": 409,
	"unknown-provider": 404,
	"unknown-model": 404,
	"unknown-material": 404,
	"unreadable-material": 422,
	"unknown-ask": 404,
	"already-answered": 409,
	"unknown-lesson": 404,
	"lesson-not-open": 409,
	"lesson-not-stopped": 409,
	"unknown-fact": 404,
	"unknown-teaching": 404,
	"search-not-ready": 409,
	"key-rejected": 422,
	"unknown-visual": 404,
	"no-code-runner": 409,
};

export interface ServerOptions {
	readonly engine: Engine;
	/** Shared secret every request must carry as `Authorization: Bearer <token>`. */
	readonly token: string;
	/** Origins allowed to call from a browser context, for example `tauri://localhost`. */
	readonly allowedOrigins: readonly string[];
	/** 0 picks a free port. */
	readonly port: number;
}

export interface RunningServer {
	readonly port: number;
	stop: () => void;
}

/**
 * Serves the engine on 127.0.0.1 only. Screens read a conversation (`GET /conversations/:id/events`),
 * the setup (`GET /setup/events`) and the library (`GET /library/events`) as server-sent events,
 * send commands (`POST /commands`) and add material (`POST /materials`). Every request needs
 * the token, because any local process could otherwise reach the engine.
 */
export function startServer({
	engine,
	token,
	allowedOrigins,
	port,
}: ServerOptions): RunningServer {
	const expected = Buffer.from(token);
	const matches = (given: string) => {
		const bytes = Buffer.from(given);
		return bytes.length === expected.length && timingSafeEqual(bytes, expected);
	};
	// Event streams may carry the token in the address instead: EventSource cannot send headers.
	// Commands change state, so they need the header.
	const authorized = (request: Request) => {
		const header = request.headers.get("authorization");
		if (header?.startsWith("Bearer ")) {
			return matches(header.slice(7));
		}
		const fromAddress = new URL(request.url).searchParams.get("token");
		return (
			request.method === "GET" && fromAddress !== null && matches(fromAddress)
		);
	};

	const corsHeaders = (request: Request): Record<string, string> => {
		const origin = request.headers.get("origin");
		if (!(origin && allowedOrigins.includes(origin))) {
			return {};
		}
		return {
			"access-control-allow-origin": origin,
			"access-control-allow-methods": "GET, POST",
			"access-control-allow-headers":
				"authorization, content-type, x-file-name, x-flawlezz-device",
			"access-control-max-age": "600",
			vary: "origin",
		};
	};

	const json = (request: Request, status: number, body: unknown) =>
		new Response(JSON.stringify(body), {
			status,
			headers: { "content-type": "application/json", ...corsHeaders(request) },
		});

	const eventStreams: Readonly<
		Record<string, (send: (event: unknown) => void) => () => void>
	> = {
		"/setup/events": (send) =>
			engine.subscribeSetup((setup) => send({ type: "setup", setup })),
		"/chats/events": (send) =>
			engine.subscribeChats((chats) => send({ type: "chats", chats })),
		"/library/events": (send) =>
			engine.subscribeLibrary((library) => send({ type: "library", library })),
	};

	function routeGet(
		request: Request,
		url: URL,
	): Promise<Response> | Response | undefined {
		const [, conversation] = url.pathname.match(conversationEvents) ?? [];
		if (conversation !== undefined) {
			return streamConversation(request, decodeURIComponent(conversation));
		}
		const subscribe = Object.hasOwn(eventStreams, url.pathname)
			? eventStreams[url.pathname]
			: undefined;
		return subscribe && stream(request, subscribe);
	}

	function routePost(
		request: Request,
		url: URL,
	): Promise<Response> | undefined {
		if (url.pathname === "/commands") {
			return runCommand(request);
		}
		if (url.pathname === "/materials") {
			return addMaterial(request, url);
		}
		return undefined;
	}

	function route(
		request: Request,
		url: URL,
	): Promise<Response> | Response | undefined {
		if (request.method === "GET") {
			return routeGet(request, url);
		}
		if (request.method === "POST") {
			return routePost(request, url);
		}
		return undefined;
	}

	const server = Bun.serve({
		hostname: "127.0.0.1",
		port,
		maxRequestBodySize: maxMaterialBytes + 1024 * 1024,
		// Event streams stay open for a whole session; keepalives keep them under this limit.
		idleTimeout: 60,
		async fetch(request) {
			if (request.method === "OPTIONS") {
				return new Response(null, {
					status: 204,
					headers: corsHeaders(request),
				});
			}
			if (!authorized(request)) {
				return json(request, 401, {
					error: { code: "unauthorized", message: "missing or wrong token" },
				});
			}

			const url = new URL(request.url);
			return (
				(await route(request, url)) ??
				json(request, 404, {
					error: {
						code: "not-found",
						message: `${request.method} ${url.pathname}`,
					},
				})
			);
		},
	});

	async function streamConversation(
		request: Request,
		id: string,
	): Promise<Response> {
		// Checked before the stream exists: its start() subscribes and arms the keepalive right away.
		if (engine.conversation(conversationId(id))) {
			return stream(
				request,
				// Conversations are never removed, so the subscription finds the one just checked.
				(send) => engine.subscribe(conversationId(id), send) ?? nothingToStop,
			);
		}
		// An earlier chat never changes: one snapshot, then only keepalives.
		const past = await engine.pastChat(conversationId(id));
		if (past) {
			return stream(request, (send) => {
				send({ type: "snapshot", conversation: past });
				return nothingToStop;
			});
		}
		return json(request, 404, {
			error: {
				code: "unknown-conversation",
				message: `no conversation "${id}"`,
			},
		});
	}

	/** An event stream fed by `subscribe`, which returns its unsubscribe function. */
	function stream(
		request: Request,
		subscribe: (send: (event: unknown) => void) => () => void,
	): Response {
		const encoder = new TextEncoder();
		let cleanup: () => void = nothingToStop;
		const body = new ReadableStream<Uint8Array>({
			start(controller) {
				const write = (text: string) =>
					controller.enqueue(encoder.encode(text));
				const unsubscribe = subscribe((event) =>
					write(`data: ${JSON.stringify(event)}\n\n`),
				);
				const keepalive = setInterval(
					() => write(": keepalive\n\n"),
					keepaliveMs,
				);
				cleanup = () => {
					clearInterval(keepalive);
					unsubscribe();
				};
				request.signal.addEventListener("abort", () => cleanup());
			},
			cancel: () => cleanup(),
		});
		return new Response(body, {
			headers: {
				"content-type": "text/event-stream",
				"cache-control": "no-store",
				...corsHeaders(request),
			},
		});
	}

	async function runCommand(request: Request): Promise<Response> {
		let input: unknown;
		try {
			input = await request.json();
		} catch {
			return json(request, 400, {
				error: { code: "invalid-command", message: "body is not JSON" },
			});
		}
		const parsed = parseCommand(input);
		if (!parsed.ok) {
			return json(request, 400, { error: parsed.error });
		}
		const result = await engine.execute(
			parsed.command,
			deviceFrom(request.headers.get("x-flawlezz-device")),
		);
		return result.ok
			? json(request, 200, result)
			: json(request, statusFor[result.error.code], { error: result.error });
	}

	/** The dropped file's name from the `x-file-name` header, or undefined when it is missing or not decodable. */
	function droppedName(request: Request): string | undefined {
		const rawName = request.headers.get("x-file-name");
		try {
			return rawName
				? decodeURIComponent(rawName).trim().slice(0, 300)
				: undefined;
		} catch {
			return undefined;
		}
	}

	/** The dropped file's bytes, or the reply that refuses it. */
	async function droppedBytes(
		request: Request,
	): Promise<Uint8Array | Response> {
		const refuse = (status: number, message: string) =>
			json(request, status, {
				error: { code: "unreadable-material", message },
			});
		const length = Number(request.headers.get("content-length") ?? 0);
		if (length > maxMaterialBytes) {
			return refuse(413, tooBig);
		}
		const bytes = new Uint8Array(await request.arrayBuffer());
		if (bytes.length > maxMaterialBytes) {
			return refuse(413, tooBig);
		}
		if (bytes.length === 0) {
			return refuse(400, "That file is empty.");
		}
		return bytes;
	}

	/**
	 * Takes a file the learner dropped in: the raw bytes as the body, the file name in the
	 * `x-file-name` header (URI encoded) and the conversation in `?conversation=`.
	 */
	async function addMaterial(request: Request, url: URL): Promise<Response> {
		const conversation = url.searchParams.get("conversation");
		const name = droppedName(request);
		if (!(conversation && name)) {
			return json(request, 400, {
				error: {
					code: "invalid-command",
					message: "needs ?conversation= and an x-file-name header",
				},
			});
		}
		const bytes = await droppedBytes(request);
		if (bytes instanceof Response) {
			return bytes;
		}
		const result = await engine.addMaterial(conversationId(conversation), {
			name,
			mediaType: request.headers.get("content-type") ?? "",
			bytes,
		});
		return result.ok
			? json(request, 200, result)
			: json(request, statusFor[result.error.code], { error: result.error });
	}

	if (server.port === undefined) {
		server.stop(true);
		throw new Error("the engine's server did not get a port");
	}
	return { port: server.port, stop: () => server.stop(true) };
}
