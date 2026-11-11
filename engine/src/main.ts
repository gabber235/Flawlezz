/**
 * The engine process. The Mac shell starts it with a token in `FLAWLEZZ_ENGINE_TOKEN`,
 * reads one ready line (`{"event":"ready","port":N}`) from stdout, and keeps stdin open.
 * When stdin closes, because the shell quit or crashed, the engine exits.
 */
import { createModels } from "@earendil-works/pi-ai";
import { fauxAssistantMessage, fauxProvider } from "@earendil-works/pi-ai/providers/faux";
import { createEngine } from "./engine.ts";
import { piTutorModel, type TutorModel } from "./model.ts";
import { startServer } from "./server.ts";

const token = process.env.FLAWLEZZ_ENGINE_TOKEN;
if (!token) {
  console.error("FLAWLEZZ_ENGINE_TOKEN is not set; the engine only runs when started by the app.");
  process.exit(2);
}

const allowedOrigins = (process.env.FLAWLEZZ_ALLOWED_ORIGINS ?? "tauri://localhost,http://tauri.localhost,http://localhost:5174").split(",");

const server = startServer({ engine: createEngine({ model: unconnectedModel() }), token, allowedOrigins, port: 0 });
console.log(JSON.stringify({ event: "ready", port: server.port }));

for await (const _ of Bun.stdin.stream()) {
  // Input is ignored; the stream only tells us when the shell goes away.
}
server.stop();
process.exit(0);

/** Stands in until connecting a real model exists: explains itself instead of failing. */
function unconnectedModel(): TutorModel {
  const faux = fauxProvider({ tokensPerSecond: 60, tokenSize: { min: 2, max: 5 } });
  const models = createModels();
  models.setProvider(faux.provider);
  const reply = () => fauxAssistantMessage("I'm not connected to an AI model yet, so I can't really answer. Connecting one is the next thing to build.");
  faux.setResponses([]);
  const model = piTutorModel(models, faux.getModel());
  return (context, signal) => {
    faux.appendResponses([reply()]);
    return model(context, signal);
  };
}
