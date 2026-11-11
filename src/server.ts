import { GoalNotFound, listGoals } from "./goal.ts";
import { LessonBusy, LessonHub, LessonNotFound, NothingToRetry, type LessonEvent, type LessonSession } from "./lesson.ts";
import { tutorModelFromSetting } from "./model.ts";

export type ApiDeps = { dataDir: string; hub: LessonHub };

const HEARTBEAT_MS = 15_000;
const json = (body: unknown, status = 200) => Response.json(body, { status });

function eventStream(session: LessonSession): Response {
  const encoder = new TextEncoder();
  let release = () => {};
  const body = new ReadableStream<Uint8Array>({
    start(controller) {
      const heartbeat = setInterval(() => controller.enqueue(encoder.encode(": keep-alive\n\n")), HEARTBEAT_MS);
      const unsubscribe = session.subscribe((event: LessonEvent) => controller.enqueue(encoder.encode(`data: ${JSON.stringify(event)}\n\n`)));
      release = () => {
        clearInterval(heartbeat);
        unsubscribe();
      };
    },
    cancel: () => release(),
  });
  return new Response(body, { headers: { "content-type": "text/event-stream", "cache-control": "no-store" } });
}

async function learnerText(req: Request): Promise<string | null> {
  const body = (await req.json().catch(() => null)) as { text?: unknown } | null;
  return typeof body?.text === "string" && body.text.trim() ? body.text.trim() : null;
}

async function route(req: Request, { dataDir, hub }: ApiDeps): Promise<Response> {
  const segments = new URL(req.url).pathname.split("/").filter(Boolean).map(decodeURIComponent);
  const [, resource, goalId, lessons, lessonId, action] = segments;
  const isPost = req.method === "POST";
  if (resource !== "goals") return json({ error: "not found" }, 404);
  if (!goalId && !isPost) return json(await listGoals(dataDir));
  if (!goalId || lessons !== "lessons") return json({ error: "not found" }, 404);

  if (!lessonId) {
    if (!isPost) return json(await hub.list(goalId));
    return json({ id: (await hub.create(goalId)).id }, 201);
  }
  const session = await hub.open(goalId, lessonId);
  if (action === "events" && !isPost) return eventStream(session);
  if (!isPost) return json({ error: "not found" }, 404);
  if (action === "turn") {
    const text = await learnerText(req);
    if (!text) return json({ error: "write something first" }, 400);
    session.send(text);
    return json({ ok: true }, 202);
  }
  if (action === "retry") {
    session.retry();
    return json({ ok: true }, 202);
  }
  if (action === "stop") {
    session.stop();
    return json({ ok: true }, 202);
  }
  return json({ error: "not found" }, 404);
}

/** Answers one API request, turning domain failures into statuses. */
export async function handleApi(req: Request, deps: ApiDeps): Promise<Response> {
  try {
    return await route(req, deps);
  } catch (e) {
    if (e instanceof GoalNotFound || e instanceof LessonNotFound) return json({ error: "not found" }, 404);
    if (e instanceof LessonBusy || e instanceof NothingToRetry) return json({ error: e.message }, 409);
    throw e;
  }
}
