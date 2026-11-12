/**
 * The engine process. The Mac shell starts it with a token in `FLAWLEZZ_ENGINE_TOKEN`,
 * reads one ready line (`{"event":"ready","port":N}`) from stdout, and keeps stdin open.
 * When stdin closes, because the shell quit or crashed, the engine exits.
 */
import { join } from "node:path";
import { homedir } from "node:os";
import { registerBunOAuthFlows } from "@earendil-works/pi-ai/bun-oauth";
import { builtinModels, builtinProviders } from "@earendil-works/pi-ai/providers/all";
import { noAmbientAuth, startAiSetup } from "./ai-setup.ts";
import { keychainCredentials } from "./credentials.ts";
import { startCodeRunner } from "./code-runner.ts";
import { folderConversationStore } from "./conversation-store.ts";
import { createEngine } from "./engine.ts";
import { openLibrary } from "./library/library.ts";
import { folderLibraryStore } from "./library/store.ts";
import { startServer } from "./server.ts";
import { fileSettings } from "./settings.ts";
import { sumsModelDefaults, tutorModelDefaults } from "./tutor-models.ts";
import { startWebSearch } from "./web-search.ts";

const token = process.env.FLAWLEZZ_ENGINE_TOKEN;
if (!token) {
  console.error("FLAWLEZZ_ENGINE_TOKEN is not set; the engine only runs when started by the app.");
  process.exit(2);
}

const allowedOrigins = (process.env.FLAWLEZZ_ALLOWED_ORIGINS ?? "tauri://localhost,http://tauri.localhost,http://localhost:5174").split(",");

// pi-ai loads sign in flows with dynamic imports a compiled binary cannot resolve; this embeds them.
registerBunOAuthFlows();
// The shell passes the app's data folder; running the engine by hand uses the same place.
const dataDir = process.env.FLAWLEZZ_DATA_DIR ?? join(homedir(), "Library", "Application Support", "app.flawlezz");
const providerIds = builtinProviders().map((p) => p.id);
const models = builtinModels({ credentials: keychainCredentials({ keychain: Bun.secrets, providerIds }), authContext: noAmbientAuth });
const settings = fileSettings(join(dataDir, "settings.json"));
const ai = await startAiSetup({ models, settings, defaults: tutorModelDefaults, sumsDefaults: sumsModelDefaults });

const library = await openLibrary({ store: folderLibraryStore(join(dataDir, "library")), reader: () => ai.reader() });

const search = await startWebSearch({ keychain: Bun.secrets, settings, apiKey: () => ai.apiKey() });

// The app ships the sandbox beside the engine and says where; without it, workspaces stay hidden.
const code = await startCodeRunner({ binary: process.env.FLAWLEZZ_SANDBOX, store: join(dataDir, "sandbox") });
if (!code.availability.available) console.error(`workspaces are off: ${code.availability.reason}`);

const server = startServer({ engine: createEngine({ ai, library, search, code, conversations: folderConversationStore(join(dataDir, "conversations")) }), token, allowedOrigins, port: 0 });
console.log(JSON.stringify({ event: "ready", port: server.port }));

for await (const _ of Bun.stdin.stream()) {
  // Input is ignored; the stream only tells us when the shell goes away.
}
server.stop();
await library.close();
process.exit(0);
