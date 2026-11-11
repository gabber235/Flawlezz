import {
  mainConversation,
  messageId,
  type Command,
  type CommandResult,
  type Conversation,
  type ConversationEvent,
  type ConversationId,
  type DropReason,
  type Setup,
} from "@flawlezz/protocol";
import type { AiSetup, SetupListener } from "./ai-setup.ts";
import { ConversationLog, type ConversationListener } from "./conversation-log.ts";
import type { Message, TutorModel } from "./model.ts";
import { tutorSystemPrompt, welcomeText } from "./tutor-voice.ts";

export interface EngineOptions {
  readonly ai: AiSetup;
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
}

export function createEngine({ ai, newId = () => crypto.randomUUID() }: EngineOptions): Engine {
  const sessions = new Map<ConversationId, Session>([[mainConversation, { log: new ConversationLog(mainConversation), transcript: [] }]]);

  // A connected tutor opens an empty conversation with the welcome, at start and once signed in with a model.
  ai.subscribe((setup) => {
    const main = sessions.get(mainConversation)!;
    if (setup.ai.status !== "connected" || !setup.ai.model || main.turn || main.log.state.messages.length > 0) return;
    main.log.publish({ type: "message-added", message: { id: messageId(newId()), role: "tutor", status: "complete", parts: [{ kind: "text", text: welcomeText }] } });
    main.transcript.push(spokenByTutor(welcomeText));
  });

  async function runTurn(session: Session, model: TutorModel, text: string, controller: AbortController): Promise<void> {
    const { log, transcript } = session;
    log.publish({ type: "message-added", message: { id: messageId(newId()), role: "learner", status: "complete", parts: [{ kind: "text", text }] } });
    transcript.push({ role: "user", content: text, timestamp: Date.now() });

    const replyId = messageId(newId());
    log.publish({ type: "message-added", message: { id: replyId, role: "tutor", status: "streaming", parts: [] } });
    // The turn ends before its final event goes out, so a listener reacting to that event can start the next turn.
    const settle = (event: ConversationEvent) => {
      session.turn = undefined;
      log.publish(event);
    };
    const drop = (reason: DropReason, detail?: string) => settle({ type: "message-dropped", messageId: replyId, reason, detail });

    try {
      for await (const event of model({ systemPrompt: tutorSystemPrompt, messages: [...transcript] }, controller.signal)) {
        switch (event.type) {
          case "text_delta":
            log.publish({ type: "text-appended", messageId: replyId, text: event.delta });
            break;
          case "done":
            transcript.push(event.message);
            settle({ type: "message-completed", messageId: replyId });
            return;
          case "error":
            return controller.signal.aborted || event.reason === "aborted" ? drop("stopped") : drop("failed", event.error.errorMessage);
        }
      }
      drop("failed", "the reply ended before it was finished");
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
        const controller = new AbortController();
        session.turn = controller;
        void runTurn(session, model, command.text, controller);
        return { ok: true };
      }
      case "stop":
        session.turn?.abort();
        return { ok: true };
    }
  }

  return {
    async execute(command) {
      return "conversationId" in command ? converse(command) : ai.execute(command);
    },
    conversation: (id) => sessions.get(id)?.log.state,
    subscribe: (id, listener) => sessions.get(id)?.log.subscribe(listener),
    get setup() {
      return ai.setup;
    },
    subscribeSetup: (listener) => ai.subscribe(listener),
  };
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
