import { useEffect, useRef, useState } from "react";
import type { AiConnection, ConversationId, LessonId, Library, SearchSetup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "../connect/ModelPicker.tsx";
import { SearchSettings } from "../connect/SearchSettings.tsx";
import { VoiceSettings } from "../voice/VoiceSettings.tsx";
import { PhoneSettings } from "../phone/PhoneSettings.tsx";
import { ConversationPane } from "./ConversationPane.tsx";
import "./chat.css";

interface ChatProps {
  readonly client: EngineClient;
  readonly conversationId: ConversationId;
  readonly ai: Extract<AiConnection, { status: "connected" }>;
  readonly search: SearchSetup;
  readonly library: Library;
  readonly onOpenLesson: (lesson: LessonId) => void;
}

/** The main chat: the place the learner comes back to, with the tutor's model top right. */
export function Chat({ client, conversationId, ai, search, library, onOpenLesson }: ChatProps) {
  return (
    <div className="chat place" data-place="chat">
      <header className="chat-bar" data-tauri-drag-region>
        <span className="chat-title" data-tauri-drag-region>
          Flawlezz
        </span>
        <ModelMenu client={client} ai={ai} search={search} library={library} />
      </header>
      <ConversationPane client={client} conversationId={conversationId} library={library} onOpenLesson={onOpenLesson} />
    </div>
  );
}

/** The tutor's model, top right: switch it, pick how it searches the web and how it hears the learner, see and remove what it remembers, or disconnect the provider. */
function ModelMenu({ client, ai, search, library }: { client: EngineClient; ai: Extract<AiConnection, { status: "connected" }>; search: SearchSetup; library: Library }) {
  const [open, setOpen] = useState(false);
  const adopted = library.teaching.filter((change) => change.status.kind === "adopted");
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
          <SearchSettings client={client} search={search} />
          <VoiceSettings />
          <PhoneSettings />
          {library.facts.length > 0 && (
            <div className="memory">
              <p className="model-sheet-title">What I remember about you</p>
              <ul className="memory-list">
                {library.facts.map((fact) => (
                  <li key={fact.id} className="memory-fact">
                    <span>{fact.text}</span>
                    <button className="memory-forget" type="button" aria-label={`Forget: ${fact.text}`} onClick={() => void client.send({ type: "forget-fact", fact: fact.id })}>
                      <svg viewBox="0 0 12 12" aria-hidden>
                        <path d="M2 2l8 8M10 2l-8 8" />
                      </svg>
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          )}
          {adopted.length > 0 && (
            <div className="memory">
              <p className="model-sheet-title">How I teach you</p>
              <ul className="memory-list">
                {adopted.map((change) => (
                  <li key={change.id} className="memory-fact">
                    <span>{change.rule}</span>
                    <button className="text-button memory-undo" type="button" aria-label={`Take back: ${change.rule}`} onClick={() => void client.send({ type: "undo-teaching", change: change.id })}>
                      Take back
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          )}
          <button className="text-button model-sheet-disconnect" onClick={() => void client.send({ type: "disconnect" })}>
            Disconnect {ai.providerName}
          </button>
        </div>
      )}
    </div>
  );
}
