import { useState } from "react";
import type { AiConnection, ChatSummary, CodeSetup, ConversationId, LessonId, Library, SearchSetup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { SettingsPage, type SectionId } from "../settings/SettingsPage.tsx";
import { ConversationPane } from "./ConversationPane.tsx";
import { EarlierChats } from "./EarlierChats.tsx";
import "./chat.css";

interface ChatProps {
  readonly client: EngineClient;
  readonly conversationId: ConversationId;
  readonly ai: Extract<AiConnection, { status: "connected" }>;
  readonly search: SearchSetup;
  readonly code: CodeSetup;
  readonly library: Library;
  readonly onOpenLesson: (lesson: LessonId) => void;
  readonly onOpenChat: (chat: ChatSummary) => void;
}

/** The main chat: the place the learner comes back to, with the tutor's model top right. */
export function Chat({ client, conversationId, ai, search, code, library, onOpenLesson, onOpenChat }: ChatProps) {
  // Open, and on which section; undefined is closed.
  const [settings, setSettings] = useState<{ section?: SectionId }>();
  return (
    <div className="chat place" data-place="chat">
      <header className="chat-bar" data-tauri-drag-region>
        <EarlierChats client={client} onOpen={onOpenChat} />
        <span className="chat-title" data-tauri-drag-region>
          Flawlezz
        </span>
        <SettingsButtons model={ai.model?.name} onOpen={(section) => setSettings({ section })} />
      </header>
      <ConversationPane client={client} conversationId={conversationId} library={library} onOpenLesson={onOpenLesson} />
      {settings && <SettingsPage client={client} ai={ai} search={search} code={code} library={library} section={settings.section} onClose={() => setSettings(undefined)} />}
    </div>
  );
}

/** Top right: the tutor's model, which opens the settings at the tutor, and a gear for all settings. */
function SettingsButtons({ model, onOpen }: { model?: string; onOpen: (section?: SectionId) => void }) {
  return (
    <div className="model-menu">
      <button className="model-chip" type="button" onClick={() => onOpen("tutor")}>
        {model ?? "Pick a model"}
      </button>
      <button className="settings-gear" type="button" aria-label="Settings" onClick={() => onOpen()}>
        <svg viewBox="0 0 20 20" aria-hidden>
          <circle cx="10" cy="10" r="2.6" />
          <path d="M10 2.5v2M10 15.5v2M2.5 10h2M15.5 10h2M4.7 4.7l1.4 1.4M13.9 13.9l1.4 1.4M4.7 15.3l1.4-1.4M13.9 6.1l1.4-1.4" />
        </svg>
      </button>
    </div>
  );
}
