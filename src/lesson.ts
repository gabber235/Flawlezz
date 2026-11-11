import { appendFile, mkdir, readdir, readFile } from "node:fs/promises";
import { join } from "node:path";
import { openGoal, type Goal } from "./goal.ts";
import type { AssistantMessage, Message, TutorModel } from "./model.ts";
import { runTurn, type Activity, type TutorTool } from "./tutor/loop.ts";
import { tutorTools } from "./tutor/tools.ts";

export class LessonBusy extends Error {
  constructor() {
    super("the tutor is still working");
  }
}
export class NothingToRetry extends Error {
  constructor() {
    super("nothing to retry");
  }
}
export class LessonNotFound extends Error {}

export type ViewMessage = { role: "tutor" | "learner"; text: string };
export type LessonState = { kind: "working"; activity: Activity } | { kind: "ready" } | { kind: "failed"; reason: string };
/** What a learner's device may see of a lesson: never tool traffic or the model's thinking. */
export type LessonView = { id: string; number: number; messages: ViewMessage[]; partial: string; state: LessonState };
export type LessonEvent =
  | { type: "snapshot"; view: LessonView }
  | { type: "busy"; activity: Activity }
  | { type: "text"; delta: string }
  | { type: "message"; message: ViewMessage }
  | { type: "idle" }
  | { type: "failed"; reason: string };
export type LessonSummary = { id: string; number: number };

const LESSON_ID = /^[a-z0-9]+-[a-z0-9]+$/;
/** Every lesson starts with this hidden cue, because models need a user message to reply to. */
const OPENING_CUE = "The learner opened a new lesson. Begin.";

function assistantText(message: AssistantMessage): string {
  return message.content.flatMap((b) => (b.type === "text" ? [b.text] : [])).join("");
}

function toView(message: Message): ViewMessage | null {
  if (message.role === "assistant") {
    const text = assistantText(message);
    return text ? { role: "tutor", text } : null;
  }
  if (message.role !== "user") return null;
  const text = typeof message.content === "string" ? message.content : message.content.flatMap((b) => (b.type === "text" ? [b.text] : [])).join("");
  return { role: "learner", text };
}

type TutorSetup = { model: TutorModel; systemPrompt: string; tools: TutorTool[] };

/** One running lesson. Owns its transcript, its single active turn, and who is watching. */
export class LessonSession {
  private state: LessonState = { kind: "ready" };
  private partial = "";
  private abort: AbortController | null = null;
  private readonly listeners = new Set<(e: LessonEvent) => void>();

  constructor(
    readonly id: string,
    private readonly number: number,
    private readonly file: string,
    private readonly messages: Message[],
    private readonly tutor: TutorSetup,
  ) {}

  view(): LessonView {
    const messages = this.messages.slice(1).flatMap((m) => toView(m) ?? []);
    return { id: this.id, number: this.number, messages, partial: this.partial, state: this.state };
  }

  /** Delivers a snapshot at once, then every change, until the returned function is called. */
  subscribe(listener: (e: LessonEvent) => void): () => void {
    listener({ type: "snapshot", view: this.view() });
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  }

  /** Adds the learner's message and starts the tutor's turn. Throws LessonBusy while one is running. */
  send(text: string): void {
    this.assertIdle();
    const message: Message = { role: "user", content: text, timestamp: Date.now() };
    this.messages.push(message);
    this.emit({ type: "message", message: { role: "learner", text } });
    this.startTurn([message]);
  }

  /** Reruns the tutor after a failed or stopped turn, without adding a message. */
  retry(): void {
    this.assertIdle();
    if (this.messages.at(-1)?.role === "assistant") throw new NothingToRetry();
    this.startTurn([]);
  }

  stop(): void {
    this.abort?.abort();
  }

  /** Starts the tutor on a lesson whose opening cue was just created. */
  begin(): void {
    this.startTurn(this.messages.slice());
  }

  private assertIdle(): void {
    if (this.state.kind === "working") throw new LessonBusy();
  }

  private emit(event: LessonEvent): void {
    for (const listener of this.listeners) listener(event);
  }

  private setBusy(activity: Activity): void {
    this.state = { kind: "working", activity };
    this.emit({ type: "busy", activity });
  }

  private async persist(message: Message): Promise<void> {
    await appendFile(this.file, `${JSON.stringify(message)}\n`);
  }

  private startTurn(unsaved: Message[]): void {
    this.abort = new AbortController();
    this.setBusy("thinking");
    void this.runToEnd(unsaved, this.abort.signal);
  }

  private async runToEnd(unsaved: Message[], signal: AbortSignal): Promise<void> {
    try {
      for (const message of unsaved) await this.persist(message);
      for await (const event of runTurn({ ...this.tutor, messages: this.messages, signal })) {
        if (event.type === "busy") this.setBusy(event.activity);
        else if (event.type === "text") {
          this.partial += event.delta;
          this.emit(event);
        } else if (event.type === "stored") {
          await this.persist(event.message);
          this.partial = "";
          const shown = toView(event.message);
          if (shown) this.emit({ type: "message", message: shown });
        } else if (event.outcome === "failed") this.finish({ kind: "failed", reason: event.reason });
        else this.finish({ kind: "ready" });
      }
    } catch (e) {
      this.finish({ kind: "failed", reason: e instanceof Error ? e.message : String(e) });
    }
  }

  private finish(state: Exclude<LessonState, { kind: "working" }>): void {
    this.state = state;
    this.partial = "";
    this.abort = null;
    this.emit(state.kind === "failed" ? { type: "failed", reason: state.reason } : { type: "idle" });
  }
}

/** The owner of all open lessons: one session per lesson, however many devices watch it. */
export class LessonHub {
  private readonly sessions = new Map<string, Promise<LessonSession>>();

  constructor(private readonly deps: { dataDir: string; model: TutorModel; rules: string }) {}

  async list(goalId: string): Promise<LessonSummary[]> {
    const goal = await openGoal(this.deps.dataDir, goalId);
    const ids = await this.lessonIds(goal);
    return ids.map((id, i) => ({ id, number: i + 1 }));
  }

  /** Creates a lesson and sets the tutor going. */
  async create(goalId: string): Promise<LessonSession> {
    const goal = await openGoal(this.deps.dataDir, goalId);
    await mkdir(goal.lessonsDir, { recursive: true });
    const id = `${Date.now().toString(36)}-${crypto.randomUUID().slice(0, 4)}`;
    const opening: Message = { role: "user", content: OPENING_CUE, timestamp: Date.now() };
    const number = (await this.lessonIds(goal)).length + 1;
    const session = new LessonSession(id, number, join(goal.lessonsDir, `${id}.jsonl`), [opening], this.tutorFor(goal));
    this.sessions.set(`${goalId}/${id}`, Promise.resolve(session));
    session.begin();
    return session;
  }

  open(goalId: string, id: string): Promise<LessonSession> {
    const key = `${goalId}/${id}`;
    let session = this.sessions.get(key);
    if (!session) {
      session = this.load(goalId, id);
      this.sessions.set(key, session);
      session.catch(() => this.sessions.delete(key));
    }
    return session;
  }

  private async load(goalId: string, id: string): Promise<LessonSession> {
    const goal = await openGoal(this.deps.dataDir, goalId);
    if (!LESSON_ID.test(id)) throw new LessonNotFound(id);
    const file = join(goal.lessonsDir, `${id}.jsonl`);
    const raw = await readFile(file, "utf8").catch(() => {
      throw new LessonNotFound(id);
    });
    const messages = raw.split("\n").filter(Boolean).map((line) => JSON.parse(line) as Message);
    const number = (await this.lessonIds(goal)).indexOf(id) + 1;
    return new LessonSession(id, number, file, messages, this.tutorFor(goal));
  }

  private async lessonIds(goal: Goal): Promise<string[]> {
    const files = await readdir(goal.lessonsDir).catch(() => []);
    return files.filter((f) => f.endsWith(".jsonl")).map((f) => f.slice(0, -".jsonl".length)).sort();
  }

  private tutorFor(goal: Goal): TutorSetup {
    const systemPrompt = `${this.deps.rules}\n\nThis goal: ${goal.title}`;
    return { model: this.deps.model, systemPrompt, tools: tutorTools(goal) };
  }
}
