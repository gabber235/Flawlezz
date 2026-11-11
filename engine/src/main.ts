/**
 * The engine process. The Mac shell starts it with a token in `FLAWLEZZ_ENGINE_TOKEN`,
 * reads one ready line (`{"event":"ready","port":N}`) from stdout, and keeps stdin open.
 * When stdin closes, because the shell quit or crashed, the engine exits.
 */
import { createModels } from "@earendil-works/pi-ai";
import { registerBunOAuthFlows } from "@earendil-works/pi-ai/bun-oauth";
import { openrouterProvider } from "@earendil-works/pi-ai/providers/openrouter";
import { noAmbientAuth, openRouterVerify, startAiSetup } from "./ai-setup.ts";
import { keychainCredentials } from "./credentials.ts";
import { createEngine } from "./engine.ts";
import { startServer } from "./server.ts";

const token = process.env.FLAWLEZZ_ENGINE_TOKEN;
if (!token) {
  console.error("FLAWLEZZ_ENGINE_TOKEN is not set; the engine only runs when started by the app.");
  process.exit(2);
}

const allowedOrigins = (process.env.FLAWLEZZ_ALLOWED_ORIGINS ?? "tauri://localhost,http://tauri.localhost,http://localhost:5174").split(",");

// pi-ai loads sign in flows with dynamic imports a compiled binary cannot resolve; this embeds them.
registerBunOAuthFlows();
const models = createModels({ credentials: keychainCredentials({ keychain: Bun.secrets, providerIds: ["openrouter"] }), authContext: noAmbientAuth });
models.setProvider(openrouterProvider());
const ai = await startAiSetup({
  models,
  providers: [{ id: "openrouter", name: "OpenRouter", tutorModelId: "anthropic/claude-sonnet-5.5", verify: openRouterVerify() }],
});

const server = startServer({ engine: createEngine({ ai }), token, allowedOrigins, port: 0 });
console.log(JSON.stringify({ event: "ready", port: server.port }));

for await (const _ of Bun.stdin.stream()) {
  // Input is ignored; the stream only tells us when the shell goes away.
}
server.stop();
process.exit(0);
