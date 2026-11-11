import { useEffect, useRef, useState } from "react";
import type { AiConnection, ConversationId, LessonId, Library } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "../connect/ModelPicker.tsx";
import { ConversationPane } from "./ConversationPane.tsx";
import "./chat.css";

interface ChatProps {
  readonly client: EngineClient;
  readonly conversationId: ConversationId;
  readonly ai: Extract<AiConnection, { status: "connected" }>;
  readonly library: Library;
  readonly onOpenLesson: (lesson: LessonId) => void;
}

/** The main chat: the place the learner comes back to, with the tutor's model top right. */
export function Chat({ client, conversationId, ai, library, onOpenLesson }: ChatProps) {
  return (
    <div className="chat place" data-place="chat">
      <header className="chat-bar" data-tauri-drag-region>
        <span className="chat-title" data-tauri-drag-region>
          Flawlezz
        </span>
        <ModelMenu client={client} ai={ai} />
      </header>
      <ConversationPane client={client} conversationId={conversationId} library={library} onOpenLesson={onOpenLesson} />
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
