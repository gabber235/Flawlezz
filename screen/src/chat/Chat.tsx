import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { messageText, type AiConnection, type ConversationId, type Library, type MaterialId, type Message } from "@flawlezz/protocol";
import type { EngineClient, SendFailure } from "../engine/client.ts";
import { ModelPicker } from "../connect/ModelPicker.tsx";
import { TypingDots } from "../controls.tsx";
import { Composer } from "./Composer.tsx";
import { layoutChat } from "./chat-layout.ts";
import { MaterialChip, ReadingCard } from "./Material.tsx";
import { useConversation } from "./use-conversation.ts";
import { useLibrary } from "./use-library.ts";
import { TutorText, type LockedAnswer } from "./TutorText.tsx";
import "./chat.css";

interface ChatProps {
  readonly client: EngineClient;
  readonly conversationId: ConversationId;
  readonly ai: Extract<AiConnection, { status: "connected" }>;
}

export function Chat({ client, conversationId, ai }: ChatProps) {
  const { conversation, connection, failure } = useConversation(client, conversationId);
  const library = useLibrary(client);
  const [sendFailure, setSendFailure] = useState<SendFailure>();
  const [adding, setAdding] = useState<string>();
  const replying = conversation.messages.some((message) => message.status === "streaming");
  const log = useStickToBottom(conversation.messages);
  // Only the newest tutor message offers buttons; tutor messages before the learner's last word are past and fade.
  const latestTutor = conversation.messages.findLast((message) => message.role === "tutor" && message.parts.some((part) => part.kind === "text"))?.id;
  const lastLearner = conversation.messages.findLastIndex((message) => message.role === "learner");
  const layout = useMemo(() => layoutChat(conversation.messages.filter((m) => m.role === "tutor").map((m) => ({ id: m.id, text: messageText(m) }))), [conversation.messages]);
  const say = useCallback(
    async (text: string): Promise<boolean> => {
      const result = await client.send({ type: "say", conversationId, text });
      setSendFailure(result.ok ? undefined : result.error);
      return result.ok;
    },
    [client, conversationId],
  );

  // Stable while nothing they depend on changes, so finished messages skip re-rendering as a reply streams in.
  const sayFromButton = useMemo(() => (replying ? undefined : (text: string) => void say(text)), [replying, say]);
  const answers = useStableAnswers(conversation.messages);
  const answer = useMemo(
    () =>
      replying
        ? undefined
        : async (ask: string, given: LockedAnswer) => {
            const result = await client.send({ type: "answer", conversationId, ask, text: given.text, ...(given.dontKnow ? { dontKnow: true } : {}) });
            setSendFailure(result.ok ? undefined : result.error);
            return result.ok;
          },
    [replying, client, conversationId],
  );

  /** Adds files one after another, so they show in the order they were dropped. */
  async function addFiles(files: readonly File[]) {
    for (const file of files) {
      setAdding(file.name);
      const result = await client.addMaterial(conversationId, file);
      setSendFailure(result.ok ? undefined : result.error);
    }
    setAdding(undefined);
  }
  const dragging = useFileDrop((files) => void addFiles(files), connection === "connected");
  const retry = (material: MaterialId) => void client.send({ type: "retry-reading", material });

  const notice =
    connection === "reconnecting" ? "Reconnecting to the engine…" : adding ? `Adding ${adding}…` : sendFailure ? sendFailureText(sendFailure) : failure;

  return (
    <div className="chat">
      {dragging && (
        <div className="drop-zone" aria-hidden>
          <p className="drop-zone-text">
            Drop to add to your material
            <small>PDFs, notes and pictures. I'll read them while we talk.</small>
          </p>
        </div>
      )}
      <header className="chat-bar" data-tauri-drag-region>
        <span className="chat-title" data-tauri-drag-region>
          Flawlezz
        </span>
        <ModelMenu client={client} ai={ai} />
      </header>
      <div className="chat-log" ref={log} role="log" aria-live="polite" aria-busy={replying}>
        {layout.pinned.length > 0 && (
          <div className="chat-pinned" aria-label="Pinned by the tutor">
            {layout.pinned.map((text, index) => (
              <TutorText key={index} text={text} onSay={sayFromButton} />
            ))}
          </div>
        )}
        <div className="chat-column">
          {conversation.messages.map((message, index) => (
            <MessageView
              key={message.id}
              message={message}
              text={layout.texts.get(message.id)}
              past={message.role === "tutor" && index < lastLearner}
              onSay={message.id === latestTutor ? sayFromButton : undefined}
              onAnswer={answer}
              answers={answers}
              library={library}
              onRetry={retry}
            />
          ))}
          {notice && <p className="chat-notice">{notice}</p>}
        </div>
      </div>
      <div className="chat-dock">
        <Composer
          replying={replying}
          disabled={connection !== "connected"}
          onSay={say}
          onStop={() => void client.send({ type: "stop", conversationId })}
          onFiles={(files) => void addFiles(files)}
        />
      </div>
    </div>
  );
}

/** The tutor's model, top right: switch it, or disconnect the provider. */
function ModelMenu({ client, ai }: { client: EngineClient; ai: Extract<AiConnection, { status: "connected" }> }) {
  const [open, setOpen] = useState(false);
  const menu = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const close = (event: Event) => {
      if (event instanceof KeyboardEvent ? event.key === "Escape" : !menu.current?.contains(event.target as Node)) setOpen(false);
    };
    document.addEventListener("pointerdown", close);
    document.addEventListener("keydown", close);
    return () => {
      document.removeEventListener("pointerdown", close);
      document.removeEventListener("keydown", close);
    };
  }, [open]);

  return (
    <div className="model-menu" ref={menu}>
      <button className="model-chip" aria-expanded={open} onClick={() => setOpen(!open)}>
        {ai.model?.name ?? "Pick a model"}
      </button>
      {open && (
        <div className="model-sheet" role="dialog" aria-label="Tutor model">
          <p className="model-sheet-title">Tutor model on {ai.providerName}</p>
          <ModelPicker
            models={ai.models}
            current={ai.model?.id}
            onPick={(model) => {
              void client.send({ type: "choose-model", model });
              setOpen(false);
            }}
          />
          <button className="text-button model-sheet-disconnect" onClick={() => void client.send({ type: "disconnect" })}>
            Disconnect {ai.providerName}
          </button>
        </div>
      )}
    </div>
  );
}

interface MessageViewProps {
  readonly message: Message;
  /** The text as laid out across the chat; defaults to the message's own text. */
  readonly text?: string;
  /** A tutor message the conversation has moved past: its quiet parts and buttons fade away. */
  readonly past?: boolean;
  readonly onSay?: (text: string) => void;
  readonly onAnswer?: (ask: string, answer: LockedAnswer) => Promise<boolean>;
  readonly answers: ReadonlyMap<string, LockedAnswer>;
  readonly library: Library;
  readonly onRetry: (material: MaterialId) => void;
}

function MessageView({ message, text = messageText(message), past = false, onSay, onAnswer, answers, library, onRetry }: MessageViewProps) {
  const [first] = message.parts;
  // A locked answer shows inside its question's card, not as a message of its own.
  if (first?.kind === "answer") return null;
  if (first?.kind === "material") return <MaterialChip name={first.name} material={library.materials.find((m) => m.id === first.material)} />;
  if (first?.kind === "reading") return <ReadingCard id={first.material} library={library} onRetry={onRetry} />;
  if (message.role === "learner") {
    return (
      <div className="bubble bubble-learner" data-status={message.status}>
        {text}
      </div>
    );
  }
  const waiting = message.status === "streaming" && text === "";
  // A message whose blocks all moved elsewhere (updated above, pinned) leaves no empty gap.
  if (!waiting && text.trim() === "") return null;
  return (
    <div className="tutor-message" data-status={message.status} data-past={past || undefined}>
      {waiting ? (
        <div className="tutor-text">
          <div className="say">
            <TypingDots label="The tutor is thinking" />
          </div>
        </div>
      ) : (
        <TutorText text={text} onSay={onSay} onAnswer={message.status === "complete" ? onAnswer : undefined} answers={answers} />
      )}
    </div>
  );
}

/** The learner's locked answers, by ask name; the same map until an answer is added. */
function useStableAnswers(messages: readonly Message[]): ReadonlyMap<string, LockedAnswer> {
  const previous = useRef<ReadonlyMap<string, LockedAnswer>>(new Map());
  const parts = messages.flatMap((message) => message.parts.filter((part) => part.kind === "answer"));
  if (parts.length !== previous.current.size) {
    previous.current = new Map(parts.map((part) => [part.ask, { text: part.text, ...(part.dontKnow ? { dontKnow: true } : {}) }]));
  }
  return previous.current;
}

function sendFailureText(failure: SendFailure): string {
  switch (failure.code) {
    case "busy":
      return "The tutor is still answering. Wait a moment, or stop the reply.";
    case "unreachable":
      return "Couldn't reach the engine. Your message wasn't sent.";
    case "not-connected":
      return "Connect an AI model first.";
    case "invalid-command":
    case "unknown-conversation":
    case "nothing-to-answer":
    case "unknown-provider":
    case "unknown-model":
    case "unknown-material":
    case "unreadable-material":
    case "unknown-ask":
      return `That didn't work: ${failure.message}`;
    case "already-answered":
      return "That answer is locked in already.";
  }
}

/**
 * Reports files dropped anywhere on the window while `enabled`, and whether files are being
 * dragged over it. Counts enter and leave events, which fire for every child element crossed.
 */
function useFileDrop(onFiles: (files: File[]) => void, enabled: boolean): boolean {
  const [dragging, setDragging] = useState(false);
  const latest = useRef(onFiles);
  latest.current = onFiles;
  useEffect(() => {
    if (!enabled) return;
    let depth = 0;
    const hasFiles = (event: DragEvent) => event.dataTransfer?.types.includes("Files") ?? false;
    const enter = (event: DragEvent) => {
      if (!hasFiles(event)) return;
      event.preventDefault();
      depth++;
      setDragging(true);
    };
    const over = (event: DragEvent) => {
      if (hasFiles(event)) event.preventDefault();
    };
    const leave = (event: DragEvent) => {
      if (!hasFiles(event)) return;
      depth = Math.max(0, depth - 1);
      if (depth === 0) setDragging(false);
    };
    const drop = (event: DragEvent) => {
      if (!hasFiles(event)) return;
      event.preventDefault();
      depth = 0;
      setDragging(false);
      const files = [...(event.dataTransfer?.files ?? [])];
      if (files.length > 0) latest.current(files);
    };
    window.addEventListener("dragenter", enter);
    window.addEventListener("dragover", over);
    window.addEventListener("dragleave", leave);
    window.addEventListener("drop", drop);
    return () => {
      window.removeEventListener("dragenter", enter);
      window.removeEventListener("dragover", over);
      window.removeEventListener("dragleave", leave);
      window.removeEventListener("drop", drop);
      setDragging(false);
    };
  }, [enabled]);
  return dragging;
}

/** Keeps the log scrolled to the newest message, unless the learner scrolled up to read. */
function useStickToBottom(dependency: unknown) {
  const ref = useRef<HTMLDivElement>(null);
  const pinned = useRef(true);
  useEffect(() => {
    const element = ref.current;
    if (!element) return;
    const onScroll = () => {
      pinned.current = element.scrollHeight - element.scrollTop - element.clientHeight < 48;
    };
    element.addEventListener("scroll", onScroll, { passive: true });
    return () => element.removeEventListener("scroll", onScroll);
  }, []);
  useLayoutEffect(() => {
    const element = ref.current;
    if (element && pinned.current) element.scrollTop = element.scrollHeight;
  }, [dependency]);
  return ref;
}
