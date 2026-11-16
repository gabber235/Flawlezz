import { useEffect, useState } from "react";
import {
	applyEvent,
	emptyConversation,
	type Conversation,
	type ConversationEvent,
	type ConversationId,
} from "@flawlezz/protocol";
import type { Connection, EngineClient } from "../engine/client.ts";

export interface ConversationView {
	readonly conversation: Conversation;
	readonly connection: Connection;
	/** Why the last reply failed, until the next message appears. */
	readonly failure?: string | undefined;
}

/** Folds an event into the view; also remembers the last failure so the screen can explain it. */
export function viewAfter(
	view: ConversationView,
	event: ConversationEvent,
): ConversationView {
	const conversation = applyEvent(view.conversation, event);
	if (event.type === "message-dropped" && event.reason === "failed") {
		return {
			...view,
			conversation,
			failure: event.detail ?? "Something went wrong.",
		};
	}
	if (event.type === "message-added" || event.type === "snapshot") {
		return { ...view, conversation, failure: undefined };
	}
	return { ...view, conversation };
}

/** Follows one conversation for as long as the component is mounted. */
export function useConversation(
	client: EngineClient,
	id: ConversationId,
): ConversationView {
	const [view, setView] = useState<ConversationView>({
		conversation: emptyConversation(id),
		connection: "connecting",
	});
	useEffect(
		() =>
			client.watchConversation(
				id,
				(event) => setView((current) => viewAfter(current, event)),
				(connection) => setView((current) => ({ ...current, connection })),
			),
		[client, id],
	);
	return view;
}
