/**
 * The stage: the built screen and a real engine with a scripted tutor, for the screen's look
 * tests. It serves `screen/dist` on `FEARLEZZ_PORT` (Fearlezz gives every run a free one), and
 * `POST /stage/<scene>` starts a fresh engine set up as that scene and answers with the address
 * the screen takes as `?engine=<url>&token=<token>`. Nothing reaches a model, the keychain or the
 * network: the AI is the faux provider from test-support.ts, and every store lives in memory.
 *
 *   bun engine/src/stage/main.ts [screen dist folder]
 */
import { join, normalize } from "node:path";
import { createEngine } from "../engine.ts";
import { type RunningServer, startServer } from "../server.ts";
import {
	offlineSources,
	testAi,
	testLibrary,
	testSearch,
} from "../test-support.ts";
import { type Scene, scenes } from "./scenes.ts";
import process from "node:process";

/** Every scene happens at the same moment, so times on screen never differ between runs. */
const sceneTime = Date.UTC(2026, 10, 16, 9, 30);

const port = Number(process.env.FEARLEZZ_PORT ?? 5180);
const dist = normalize(
	process.argv[2] ?? join(import.meta.dir, "../../../screen/dist"),
);
const origin = `http://127.0.0.1:${port}`;

let engine: { server: RunningServer; token: string } | undefined;

async function startScene(
	scene: Scene,
): Promise<{ server: RunningServer; token: string }> {
	const test = await testAi({
		connected: scene.connected,
		responses: [...(scene.responses ?? [])],
		lessonResponses: [...(scene.lessonResponses ?? [])],
	});
	const library = await testLibrary(test.ai);
	scene.prepare?.(library);
	let next = 0;
	const token = crypto.randomUUID();
	const server = startServer({
		engine: createEngine({
			ai: test.ai,
			library,
			newId: () => `m${++next}`,
			now: () => sceneTime,
			search: await testSearch(test.ai),
			sources: offlineSources,
		}),
		token,
		allowedOrigins: [origin],
		port: 0,
	});
	return { server, token };
}

/** A file of the built screen; any other path is the app itself, which routes on its own. */
function screenFile(pathname: string): Bun.BunFile {
	const path = normalize(join(dist, pathname));
	return Bun.file(path.startsWith(dist) ? path : join(dist, "index.html"));
}

const scenePath = /^\/stage\/([\w-]+)$/;

Bun.serve({
	hostname: "127.0.0.1",
	port,
	async fetch(request) {
		const url = new URL(request.url);
		const sceneName = url.pathname.match(scenePath)?.[1];
		if (sceneName !== undefined && request.method === "POST") {
			const scene = scenes[sceneName];
			if (!scene) {
				return new Response(`no scene ${sceneName}`, { status: 404 });
			}
			engine?.server.stop();
			engine = await startScene(scene);
			return Response.json({
				url: `http://127.0.0.1:${engine.server.port}`,
				token: engine.token,
			});
		}
		const file = screenFile(url.pathname === "/" ? "index.html" : url.pathname);
		return (await file.exists())
			? new Response(file)
			: new Response(Bun.file(join(dist, "index.html")));
	},
});

// biome-ignore lint/suspicious/noConsole: the stage is a developer tool run in a terminal; this line says where it serves.
console.log(`stage on ${origin}, serving ${dist}`);
