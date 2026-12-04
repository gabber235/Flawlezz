/**
 * The stage: the built screen and a real engine with a scripted tutor, for the screen's look
 * tests. It serves `screen/dist` on `FEARLEZZ_PORT` (Fearlezz gives every run a free one), and
 * `POST /stage/<scene>` starts a fresh engine set up as that scene and answers with the address
 * the screen takes as `?engine=<url>&token=<token>`. `POST /stage-engine/stop` and `/start` take
 * that engine off the network and bring it back on the same address, as when the engine or the
 * Mac goes away. Nothing reaches a model, the keychain or the network: the AI is the faux
 * provider from test-support.ts, and every store lives in memory.
 *
 *   bun engine/src/stage/main.ts [screen dist folder]
 */
import { readFileSync } from "node:fs";
import { join, normalize } from "node:path";
import process from "node:process";
import { mainConversation, messageId } from "@flawlezz/protocol";
import type { CodeRunner } from "../code-runner.ts";
import type { CodeService } from "../code-setup.ts";
import {
	type ConversationStore,
	chatKey,
	memoryConversationStore,
} from "../conversation-store.ts";
import { createEngine, type Engine } from "../engine.ts";
import type { Page } from "../page.ts";
import { type RunningServer, startServer } from "../server.ts";
import type { OpenSources } from "../sources.ts";
import {
	offlineSources,
	scriptedRunner,
	testAi,
	testLibrary,
	testSearch,
} from "../test-support.ts";
import { type EarlierChat, type Scene, scenes } from "./scenes.ts";

/**
 * Every scene happens at the same moment, so times on screen never differ between runs. The
 * stage answers each scene with it, and the look tests fix the browser's clock to it.
 */
const sceneTime = Date.UTC(2026, 10, 16, 9, 30);

const port = Number(process.env.FEARLEZZ_PORT ?? 5180);
const dist = normalize(
	process.argv[2] ?? join(import.meta.dir, "../../../screen/dist"),
);
const origin = `http://127.0.0.1:${port}`;

/**
 * The app's Content-Security-Policy (shell/tauri.conf.json), sent with the screen's page so the
 * look tests run under the same rules as the app: a script the app would refuse fails here too.
 * The visual frame's host page goes without it, as the shell serves it on its own scheme.
 */
const appPolicy: string = JSON.parse(
	readFileSync(join(import.meta.dir, "../../../shell/tauri.conf.json"), "utf8"),
).app.security.csp;

/** A file of the built screen as the app serves it: HTML pages under the app's policy. */
function screenResponse(file: Bun.BunFile, name: string): Response {
	const page =
		file.type.startsWith("text/html") && !name.endsWith("visual-frame.html");
	return new Response(file, {
		headers: page ? { "Content-Security-Policy": appPolicy } : {},
	});
}

const byName = new Map<string, Scene>(Object.entries(scenes));

/** A code service that is ready with `runner`, as when the learner turned code on. */
function readyCode(runner: CodeRunner): CodeService {
	const setup = { status: "ready", languages: [] } as const;
	return {
		setup,
		subscribe(listener) {
			listener(setup);
			return () => {
				// Nothing to stop: this setup never changes.
			};
		},
		execute: async () => ({ ok: true }),
		runner,
	};
}

/** Pages the tutor can read, by address; searching finds nothing, and any other page is offline. */
function readablePages(pages: readonly Page[]): OpenSources {
	return {
		search: async () => [],
		read: (url) => {
			const page = pages.find((candidate) => candidate.url === url);
			return page ? Promise.resolve(page) : offlineSources.read(url);
		},
	};
}

/** Saves the main chats of earlier openings, as the app keeps them, so the scene opens after them. */
async function saveEarlier(
	store: ConversationStore,
	chats: readonly EarlierChat[],
): Promise<void> {
	for (const [chatIndex, chat] of chats.entries()) {
		const messages = chat.said.map(([role, text], index) => ({
			id: messageId(`earlier-${chatIndex}-${index}`),
			role,
			status: "complete" as const,
			parts: [{ kind: "text" as const, text }],
		}));
		// biome-ignore lint/performance/noAwaitInLoops: the memory store saves at once; order keeps the keys sorted as written
		await store.save(chatKey(chat.at), {
			conversation: { id: mainConversation, messages },
			transcript: [],
		});
	}
}

async function sceneEngine(scene: Scene): Promise<Engine> {
	const { code, known, earlier = [], pages, connected = true, ...ai } = scene;
	const test = await testAi({ ...ai, connected });
	const library = await testLibrary(test.ai);
	known?.(library);
	const conversations = memoryConversationStore();
	await saveEarlier(conversations, earlier);
	let next = 0;
	return createEngine({
		ai: test.ai,
		library,
		newId: () => `m${++next}`,
		now: () => sceneTime,
		search: await testSearch(test.ai),
		sources: pages ? readablePages(pages) : offlineSources,
		conversations,
		...(code ? { code: readyCode(scriptedRunner().runner) } : {}),
	});
}

/** The engine of the scene being played, and where it listens; the stage holds one at a time. */
interface Playing {
	readonly engine: Engine;
	readonly token: string;
	readonly port: number;
	server?: RunningServer | undefined;
}

let playing: Playing | undefined;

function serve(engine: Engine, token: string, enginePort: number) {
	return startServer({
		engine,
		token,
		allowedOrigins: [origin],
		port: enginePort,
	});
}

async function startScene(scene: Scene): Promise<Playing> {
	const engine = await sceneEngine(scene);
	const token = crypto.randomUUID();
	const server = serve(engine, token, 0);
	return { engine, token, port: server.port, server };
}

/** A file of the built screen; any other path is the app itself, which routes on its own. */
function screenFile(pathname: string): Bun.BunFile {
	const path = normalize(join(dist, pathname));
	return Bun.file(path.startsWith(dist) ? path : join(dist, "index.html"));
}

const scenePath = /^\/stage\/([\w-]+)$/;

/** Takes the playing engine off the network, or puts it back on the same port. */
function switchEngine(action: string): Response {
	if (!playing) {
		return new Response("no scene is playing", { status: 409 });
	}
	if (action === "stop") {
		playing.server?.stop();
		playing.server = undefined;
		return new Response("stopped");
	}
	if (action === "start") {
		playing.server ??= serve(playing.engine, playing.token, playing.port);
		return new Response("started");
	}
	return new Response(`no action ${action}`, { status: 404 });
}

Bun.serve({
	hostname: "127.0.0.1",
	port,
	async fetch(request) {
		const url = new URL(request.url);
		const sceneName = url.pathname.match(scenePath)?.[1];
		if (sceneName !== undefined && request.method === "POST") {
			const scene = byName.get(sceneName);
			if (!scene) {
				return new Response(`no scene ${sceneName}`, { status: 404 });
			}
			playing?.server?.stop();
			playing = await startScene(scene);
			return Response.json({
				url: `http://127.0.0.1:${playing.port}`,
				token: playing.token,
				time: sceneTime,
			});
		}
		if (
			url.pathname.startsWith("/stage-engine/") &&
			request.method === "POST"
		) {
			return switchEngine(url.pathname.slice("/stage-engine/".length));
		}
		const name = url.pathname === "/" ? "index.html" : url.pathname;
		const file = screenFile(name);
		return (await file.exists())
			? screenResponse(file, name)
			: screenResponse(Bun.file(join(dist, "index.html")), "index.html");
	},
});

// biome-ignore lint/suspicious/noConsole: the stage is a developer tool run in a terminal; this line says where it serves.
console.log(`stage on ${origin}, serving ${dist}`);
