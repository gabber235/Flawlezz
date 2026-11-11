import {
  mainConversation,
  messageId,
  type Command,
  type CommandResult,
  type Conversation,
  type ConversationEvent,
  type ConversationId,
  type DropReason,
  type Library,
  type MaterialId,
  type Setup,
} from "@flawlezz/protocol";
import type { AiSetup, SetupListener } from "./ai-setup.ts";
import { ConversationLog, type ConversationListener } from "./conversation-log.ts";
import { MaterialProblem, type IncomingFile } from "./library/extract.ts";
import type { LibraryListener, MaterialLibrary } from "./library/library.ts";
import type { AssistantMessage, Message, ToolCall, TutorModel } from "./model.ts";
import { runToolCall, tutorTools } from "./tutor-tools.ts";
import { libraryContext, tutorSystemPrompt, welcomeText } from "./tutor-voice.ts";

/** The result of adding material: its id, or why it was not taken. */
export type AddMaterialResult = { readonly ok: true; readonly material: MaterialId } | Extract<CommandResult, { ok: false }>;

export interface EngineOptions {
  readonly ai: AiSetup;
  readonly library: MaterialLibrary;
  /** Makes message ids. Defaults to random UUIDs. */
  readonly newId?: () => string;
}

/**
 * One conversation's state inside the engine. The log is what screens see; the transcript
 * is what the model sees, including parts screens never get (thinking, tool calls).
 */
interface Session {
  readonly log: ConversationLog;
  readonly transcript: Message[];
  turn?: AbortController;
}

export interface Engine {
  /** Runs a command. A `say` returns once the reply has started; watch the conversation for the rest. */
  execute(command: Command): Promise<CommandResult>;
  conversation(id: ConversationId): Conversation | undefined;
  /** Sends a snapshot, then every event. Returns the unsubscribe function, or undefined for an unknown conversation. */
  subscribe(id: ConversationId, listener: ConversationListener): (() => void) | undefined;
  readonly setup: Setup;
  /** Sends the current setup, then every change. Returns the unsubscribe function. */
  subscribeSetup(listener: SetupListener): () => void;
  /**
   * Takes material the learner added in a conversation: it shows there with a live reading
   * card, reading starts in the background, and the tutor replies while it reads.
   */
  addMaterial(id: ConversationId, file: IncomingFile): Promise<AddMaterialResult>;
  readonly library: Library;
  /** Sends the current library, then every change. Returns the unsubscribe function. */
  subscribeLibrary(listener: LibraryListener): () => void;
}

export function createEngine({ ai, library, newId = () => crypto.randomUUID() }: EngineOptions): Engine {
  const sessions = new Map<ConversationId, Session>([[mainConversation, { log: new ConversationLog(mainConversation), transcript: [] }]]);

  // A connected tutor opens an empty conversation with the welcome, at start and once signed in with a model.
  ai.subscribe((setup) => {
    library.modelChanged();
    const main = sessions.get(mainConversation)!;
    if (setup.ai.status !== "connected" || !setup.ai.model || main.turn || main.log.state.messages.length > 0) return;
    main.log.publish({ type: "message-added", message: { id: messageId(newId()), role: "tutor", status: "complete", parts: [{ kind: "text", text: welcomeText }] } });
    main.transcript.push(spokenByTutor(welcomeText));
  });

  /** Starts the tutor's reply to the transcript as it stands. */
  function startTurn(session: Session, model: TutorModel): void {
    const controller = new AbortController();
    session.turn = controller;
    void runTurn(session, model, controller);
  }

  async function runTurn(session: Session, model: TutorModel, controller: AbortController): Promise<void> {
    const { log, transcript } = session;
    const replyId = messageId(newId());
    log.publish({ type: "message-added", message: { id: replyId, role: "tutor", status: "streaming", parts: [] } });
    // The turn ends before its final event goes out, so a listener reacting to that event can start the next turn.
    const settle = (event: ConversationEvent) => {
      session.turn = undefined;
      log.publish(event);
    };
    const drop = (reason: DropReason, detail?: string) => settle({ type: "message-dropped", messageId: replyId, reason, detail });
    const tools = tutorTools(library);
    let wrote = false;

    try {
      // Each round streams text and may call tools; their results go back for another round, all in one reply.
      for (let round = 0; round < maxToolRounds; round++) {
        let reply: AssistantMessage | undefined;
        let separated = !wrote;
        const context = { systemPrompt: tutorSystemPrompt + libraryContext(library.library), messages: [...transcript], tools: tools.map((t) => t.tool) };
        for await (const event of model(context, controller.signal)) {
          if (event.type === "text_delta") {
            // Text after a tool round starts a new paragraph.
            if (!separated) {
              log.publish({ type: "text-appended", messageId: replyId, text: "\n\n" });
              separated = true;
            }
            log.publish({ type: "text-appended", messageId: replyId, text: event.delta });
            wrote = true;
          } else if (event.type === "done") {
            reply = event.message;
          } else if (event.type === "error") {
            return controller.signal.aborted || event.reason === "aborted" ? drop("stopped") : drop("failed", event.error.errorMessage);
          }
        }
        if (!reply) return drop("failed", "the reply ended before it was finished");
        transcript.push(reply);
        const calls = reply.content.filter((part): part is ToolCall => part.type === "toolCall");
        if (reply.stopReason !== "toolUse" || calls.length === 0) break;
        for (const call of calls) {
          const { text, isError } = await runToolCall(tools, call);
          transcript.push({ role: "toolResult", toolCallId: call.id, toolName: call.name, content: [{ type: "text", text }], isError, timestamp: Date.now() });
        }
        if (controller.signal.aborted) return drop("stopped");
      }
      settle({ type: "message-completed", messageId: replyId });
    } catch (error) {
      if (controller.signal.aborted) drop("stopped");
      else drop("failed", error instanceof Error ? error.message : String(error));
    }
  }

  async function converse(command: Extract<Command, { conversationId: ConversationId }>): Promise<CommandResult> {
    const session = sessions.get(command.conversationId);
    if (!session) return { ok: false, error: { code: "unknown-conversation", message: `no conversation "${command.conversationId}"` } };
    switch (command.type) {
      case "say": {
        if (session.turn) return { ok: false, error: { code: "busy", message: "the tutor is still replying" } };
        const model = ai.tutorModel();
        if (!model) return { ok: false, error: { code: "not-connected", message: "connect an AI model first" } };
        session.log.publish({ type: "message-added", message: { id: messageId(newId()), role: "learner", status: "complete", parts: [{ kind: "text", text: command.text }] } });
        session.transcript.push({ role: "user", content: command.text, timestamp: Date.now() });
        startTurn(session, model);
        return { ok: true };
      }
      case "answer": {
        if (session.turn) return { ok: false, error: { code: "busy", message: "the tutor is still replying" } };
        const asks = asksIn(session.log.state);
        if (!asks.asked.has(command.ask)) return { ok: false, error: { code: "unknown-ask", message: `the tutor asked nothing called "${command.ask}"` } };
        // The app owns the lock: an answer, once given, stays.
        if (asks.answered.has(command.ask)) return { ok: false, error: { code: "already-answered", message: "that question is already answered" } };
        const text = command.dontKnow ? "" : command.text.trim();
        if (!command.dontKnow && !text) return { ok: false, error: { code: "invalid-command", message: "an answer needs text, or dontKnow" } };
        const model = ai.tutorModel();
        if (!model) return { ok: false, error: { code: "not-connected", message: "connect an AI model first" } };
        session.log.publish({
          type: "message-added",
          message: { id: messageId(newId()), role: "learner", status: "complete", parts: [{ kind: "answer", ask: command.ask, text, ...(command.dontKnow ? { dontKnow: true as const } : {}) }] },
        });
        session.transcript.push({ role: "user", content: `(My locked answer to ${command.ask}: ${command.dontKnow ? "I don't know." : text})`, timestamp: Date.now() });
        startTurn(session, model);
        return { ok: true };
      }
      case "stop":
        session.turn?.abort();
        return { ok: true };
    }
  }

  async function addMaterial(id: ConversationId, file: IncomingFile): Promise<AddMaterialResult> {
    const session = sessions.get(id);
    if (!session) return { ok: false, error: { code: "unknown-conversation", message: `no conversation "${id}"` } };
    let material;
    try {
      material = await library.add(file);
    } catch (error) {
      if (error instanceof MaterialProblem) return { ok: false, error: { code: "unreadable-material", message: error.message } };
      throw error;
    }
    const { log, transcript } = session;
    log.publish({ type: "message-added", message: { id: messageId(newId()), role: "learner", status: "complete", parts: [{ kind: "material", material: material.id, name: material.name }] } });
    log.publish({ type: "message-added", message: { id: messageId(newId()), role: "tutor", status: "complete", parts: [{ kind: "reading", material: material.id }] } });
    transcript.push({ role: "user", content: `(I added "${material.name}", ${material.extent}. The app reads it in the background and shows the reading.)`, timestamp: Date.now() });
    const model = ai.tutorModel();
    if (model && !session.turn) startTurn(session, model);
    return { ok: true, material: material.id };
  }

  return {
    async execute(command) {
      if ("conversationId" in command) return converse(command);
      if (command.type === "retry-reading" || command.type === "remove-material") return library.execute(command);
      return ai.execute(command);
    },
    addMaterial,
    get library() {
      return library.library;
    },
    subscribeLibrary: (listener) => library.subscribe(listener),
    conversation: (id) => sessions.get(id)?.log.state,
    subscribe: (id, listener) => sessions.get(id)?.log.subscribe(listener),
    get setup() {
      return ai.setup;
    },
    subscribeSetup: (listener) => ai.subscribe(listener),
  };
}

/** A turn stops calling tools after this many rounds, so a looping model cannot run up costs. */
const maxToolRounds = 6;

/** The ask blocks the tutor wrote, `:::ask[...]{#name}`, and the ones the learner answered. */
function asksIn(conversation: Conversation): { readonly asked: ReadonlySet<string>; readonly answered: ReadonlySet<string> } {
  const asked = new Set<string>();
  const answered = new Set<string>();
  for (const message of conversation.messages) {
    for (const part of message.parts) {
      if (part.kind === "answer") answered.add(part.ask);
      if (part.kind === "text" && message.role === "tutor") for (const match of part.text.matchAll(/^ *:{3,}ask\b[^\n{]*\{[^}\n]*#([\w-]+)/gm)) asked.add(match[1]!);
    }
  }
  return { asked, answered };
}

/** A tutor message the engine wrote itself, in the transcript so the model knows it was said. */
function spokenByTutor(text: string): Message {
  return {
    role: "assistant",
    content: [{ type: "text", text }],
    api: "flawlezz",
    provider: "flawlezz",
    model: "welcome",
    usage: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, totalTokens: 0, cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 } },
    stopReason: "stop",
    timestamp: Date.now(),
  };
}
