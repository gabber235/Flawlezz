import { useEffect, useRef, useState } from "react";
import {
	mainConversation,
	type ChatSummary,
	type LessonId,
	type Setup,
} from "@flawlezz/protocol";
import { EarlierChat } from "./chat/EarlierChats.tsx";
import { Chat } from "./chat/Chat.tsx";
import { useLibrary } from "./chat/use-library.ts";
import type { EngineClient } from "./engine/client.ts";
import { LessonPlace } from "./lesson/LessonPlace.tsx";

type Place =
	| { readonly kind: "chat" }
	| { readonly kind: "lesson"; readonly lesson: LessonId }
	| { readonly kind: "earlier"; readonly chat: ChatSummary };

interface StudyProps {
	readonly client: EngineClient;
	readonly setup: Setup;
}

/**
 * Where the learner is: the main chat, a lesson, or an earlier chat, each its own place. A
 * lesson that opens takes them there; stopping it, here or on another screen, brings them
 * back to the chat.
 */
export function Study({ client, setup }: StudyProps) {
	const library = useLibrary(client);
	const [place, setPlace] = useState<Place>({ kind: "chat" });
	// Each lesson takes the learner there once when it opens, so going back to the chat sticks.
	const taken = useRef(new Set<LessonId>());

	useEffect(() => {
		const open = library.lessons.find(
			(candidate) => candidate.status.kind === "open",
		);
		if (open && !taken.current.has(open.id)) {
			taken.current.add(open.id);
			setPlace({ kind: "lesson", lesson: open.id });
			return;
		}
		// A stopped lesson leaves; a resumed one may take the learner in again.
		for (const lesson of library.lessons) {
			if (lesson.status.kind === "stopped") {
				taken.current.delete(lesson.id);
			}
		}
		setPlace((current) =>
			current.kind === "lesson" &&
			library.lessons.find((l) => l.id === current.lesson)?.status.kind ===
				"stopped"
				? { kind: "chat" }
				: current,
		);
	}, [library.lessons]);

	const lesson =
		place.kind === "lesson"
			? library.lessons.find((l) => l.id === place.lesson)
			: undefined;
	if (lesson) {
		return (
			<LessonPlace
				key={lesson.id}
				client={client}
				lesson={lesson}
				library={library}
				onDone={() => setPlace({ kind: "chat" })}
				seesImages={setup.ai.model?.seesImages}
			/>
		);
	}
	if (place.kind === "earlier") {
		return (
			<EarlierChat
				key={place.chat.conversation}
				client={client}
				chat={place.chat}
				library={library}
				onBack={() => setPlace({ kind: "chat" })}
			/>
		);
	}
	return (
		<Chat
			client={client}
			conversationId={mainConversation}
			setup={setup}
			library={library}
			onOpenLesson={(id) => setPlace({ kind: "lesson", lesson: id })}
			onOpenChat={(chat) => setPlace({ kind: "earlier", chat })}
		/>
	);
}
