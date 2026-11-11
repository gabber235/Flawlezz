import { join } from "node:path";
import index from "./client/index.html";
import { LessonHub } from "./lesson.ts";
import { tutorModelFromSetting } from "./model.ts";
import { handleApi } from "./server.ts";

const root = join(import.meta.dir, "..");
const dataDir = process.env.FLAWLEZZ_DATA ?? join(root, "data");
const model = tutorModelFromSetting(process.env.FLAWLEZZ_MODEL ?? "openrouter/anthropic/claude-opus-5.5", "medium");
const rules = await Bun.file(join(import.meta.dir, "tutor", "rules.md")).text();
const deps = { dataDir, hub: new LessonHub({ dataDir, model, rules }) };

// Local only until the devices slice adds a way to tell who is connecting.
const server = Bun.serve({
  hostname: "127.0.0.1",
  port: Number(process.env.PORT ?? 4173),
  idleTimeout: 255,
  routes: { "/": index, "/api/*": (req) => handleApi(req, deps) },
});
console.log(`Flawlezz hub on ${server.url}`);
