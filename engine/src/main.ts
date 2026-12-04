/**
 * The engine process. The Mac shell starts it with a token in `FLAWLEZZ_ENGINE_TOKEN`,
 * reads one ready line (`{"event":"ready","port":N}`) from stdout, and keeps stdin open.
 * When stdin closes, because the shell quit or crashed, the engine exits.
 */

import { homedir } from "node:os";
import { join } from "node:path";
import process from "node:process";
import { registerBunOAuthFlows } from "@earendil-works/pi-ai/bun-oauth";
import {
	builtinModels,
	builtinProviders,
} from "@earendil-works/pi-ai/providers/all";
import { noAmbientAuth, startAiSetup } from "./ai-setup.ts";
import { type RunnerEntry, runnerFiles, startCodeSetup } from "./code-setup.ts";
import { folderConversationStore } from "./conversation-store.ts";
import { keychainCredentials } from "./credentials.ts";
import { createEngine } from "./engine.ts";
import { folderJournal } from "./journal.ts";
import { openLibrary } from "./library/library.ts";
import { folderLibraryStore } from "./library/store.ts";
import { journalProblems, logProblem } from "./log.ts";
import { startServer } from "./server.ts";
import { fileSettings } from "./settings.ts";
import { backgroundModelDefaults, tutorModelDefaults } from "./tutor-models.ts";
import { startWebSearch } from "./web-search.ts";

const token = process.env.FLAWLEZZ_ENGINE_TOKEN;
if (!token) {
	logProblem(
		"FLAWLEZZ_ENGINE_TOKEN is not set; the engine only runs when started by the app.",
	);
	process.exit(2);
}

const allowedOrigins = (
	process.env.FLAWLEZZ_ALLOWED_ORIGINS ??
	"tauri://localhost,http://tauri.localhost,http://localhost:5174"
).split(",");

// pi-ai loads sign in flows with dynamic imports a compiled binary cannot resolve; this embeds them.
registerBunOAuthFlows();
// The shell passes the app's data folder; running the engine by hand uses the same place.
const dataDir =
	process.env.FLAWLEZZ_DATA_DIR ??
	join(homedir(), "Library", "Application Support", "app.flawlezz");
const providerIds = builtinProviders().map((p) => p.id);
const models = builtinModels({
	credentials: keychainCredentials({ keychain: Bun.secrets, providerIds }),
	authContext: noAmbientAuth,
});
const settings = fileSettings(join(dataDir, "settings.json"));
// What happens is recorded for looking back at a problem; see journal.ts.
const journal = await folderJournal(join(dataDir, "journal"));
journalProblems(journal);
const ai = await startAiSetup({
	models,
	settings,
	defaults: tutorModelDefaults,
	backgroundDefaults: backgroundModelDefaults,
	journal,
});

const library = await openLibrary({
	store: folderLibraryStore(join(dataDir, "library")),
	reader: () => ai.reader(),
});

const search = await startWebSearch({
	keychain: Bun.secrets,
	settings,
	apiKey: (provider) => ai.apiKey(provider),
});

// The runner files this build was made with; build.ts fills it in from sandbox-build's manifest.
declare const FLAWLEZZ_RUNNER_MANIFEST: readonly RunnerEntry[];
const shipped =
	typeof FLAWLEZZ_RUNNER_MANIFEST === "undefined"
		? []
		: FLAWLEZZ_RUNNER_MANIFEST;
// The GitHub release of this build's version, which carries those files; build.ts fills it in.
declare const FLAWLEZZ_RUNNER_BASE: string;
const runnerBase =
	typeof FLAWLEZZ_RUNNER_BASE === "undefined" ? "" : FLAWLEZZ_RUNNER_BASE;
// The devenv points at its own sandbox build; everyone else downloads the runner from settings.
const code = await startCodeSetup({
	dataDir,
	files: runnerFiles(shipped, runnerBase),
	builtHere: process.env.FLAWLEZZ_SANDBOX,
});
if (!code.runner.availability.available) {
	logProblem(`workspaces are off: ${code.runner.availability.reason}`);
}

const server = startServer({
	engine: createEngine({
		ai,
		library,
		search,
		code,
		conversations: folderConversationStore(join(dataDir, "conversations")),
		journal,
	}),
	token,
	allowedOrigins,
	port: 0,
});
// biome-ignore lint/suspicious/noConsole: stdout carries the events the Mac shell acts on; this is the ready event.
console.log(JSON.stringify({ event: "ready", port: server.port }));

for await (const _ of Bun.stdin.stream()) {
	// Input is ignored; the stream only tells us when the shell goes away.
}
server.stop();
await library.close();
await journal.flushed();
process.exit(0);
