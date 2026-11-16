import { useState } from "react";
import type {
	ChatSummary,
	ConversationId,
	LessonId,
	Library,
	Setup,
} from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { SettingsPage, type SectionId } from "../settings/SettingsPage.tsx";
import { ConversationPane } from "./ConversationPane.tsx";
import { EarlierChats } from "./EarlierChats.tsx";
import "./chat.css";

interface ChatProps {
	readonly client: EngineClient;
	readonly conversationId: ConversationId;
	readonly setup: Setup;
	readonly library: Library;
	readonly onOpenLesson: (lesson: LessonId) => void;
	readonly onOpenChat: (chat: ChatSummary) => void;
}

/** Top right: the tutor's model, which opens the settings at the tutor, and a gear for all settings. */
function SettingsButtons({
	model,
	onOpen,
}: {
	model?: string | undefined;
	onOpen: (section?: SectionId) => void;
}) {
	return (
		<div className="model-menu">
			<button
				className="model-chip"
				type="button"
				onClick={() => onOpen("tutor")}
			>
				{model ?? "Pick a model"}
			</button>
			<button
				className="settings-gear"
				type="button"
				aria-label="Settings"
				onClick={() => onOpen()}
			>
				<svg viewBox="0 0 24 24" aria-hidden={true}>
					<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z" />
					<circle cx="12" cy="12" r="3" />
				</svg>
			</button>
		</div>
	);
}

/** The main chat: the place the learner comes back to, with the tutor's model top right. */
export function Chat({
	client,
	conversationId,
	setup,
	library,
	onOpenLesson,
	onOpenChat,
}: ChatProps) {
	// Open, and on which section; undefined is closed.
	const [settings, setSettings] = useState<{
		section?: SectionId | undefined;
	}>();
	return (
		<div className="chat place" data-place="chat">
			<header className="chat-bar" data-tauri-drag-region={true}>
				<EarlierChats client={client} onOpen={onOpenChat} />
				<span className="chat-title" data-tauri-drag-region={true}>
					Flawlezz
				</span>
				<SettingsButtons
					model={setup.ai.model?.name}
					onOpen={(section) => setSettings({ section })}
				/>
			</header>
			<ConversationPane
				client={client}
				conversationId={conversationId}
				library={library}
				onOpenLesson={onOpenLesson}
				seesImages={setup.ai.model?.seesImages}
			/>
			{settings ? (
				<SettingsPage
					client={client}
					setup={setup}
					library={library}
					section={settings.section}
					onClose={() => setSettings(undefined)}
				/>
			) : null}
		</div>
	);
}
