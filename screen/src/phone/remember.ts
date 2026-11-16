import {
	applyEvent,
	emptyConversation,
	emptyLibrary,
	type Conversation,
	type ConversationId,
	type Library,
	type Setup,
} from "@flawlezz/protocol";
import type { EngineClient, SendFailure } from "../engine/client.ts";
import { noop } from "../noop.ts";

/**
 * The phone keeps what it last saw of the Mac's engine: the setup, the library and each
 * conversation it opened. While the Mac is asleep or off, the app shows that, read only, so
 * the map and past lessons stay there; anything sent is refused until the Mac is back.
 */
const keys = {
	setup: "flawlezz.seen.setup",
	library: "flawlezz.seen.library",
	conversation: (id: ConversationId) => `flawlezz.seen.conversation.${id}`,
};

const away: SendFailure = {
	code: "unreachable",
	message: "Your Mac is asleep or off. This goes through once it is back.",
};

/** Without what was still being written or heard: on the phone that only made sense live. */
function settled(conversation: Conversation): Conversation {
	const { listening: _, ...rest } = conversation;
	return {
		...rest,
		messages: conversation.messages.filter(
			(message) => message.status !== "streaming",
		),
	};
}

function keep(storage: Storage, key: string, value: unknown) {
	try {
		storage.setItem(key, JSON.stringify(value));
	} catch {
		// Full or blocked storage only loses the offline view, never the live one.
	}
}

function recall<T>(storage: Storage, key: string): T | undefined {
	try {
		const text = storage.getItem(key);
		return text ? (JSON.parse(text) as T) : undefined;
	} catch {
		return undefined;
	}
}

/** Wraps the live client so everything it streams is also kept in `storage`. */
export function remembering(
	client: EngineClient,
	storage: Storage,
): EngineClient {
	return {
		...client,
		watchSetup: (onSetup, onConnection) =>
			client.watchSetup((setup) => {
				keep(storage, keys.setup, setup);
				onSetup(setup);
			}, onConnection),
		watchLibrary: (onLibrary, onConnection) =>
			client.watchLibrary((library) => {
				keep(storage, keys.library, library);
				onLibrary(library);
			}, onConnection),
		watchConversation(id, onEvent, onConnection) {
			let conversation: Conversation | undefined;
			return client.watchConversation(
				id,
				(event) => {
					conversation = applyEvent(
						conversation ?? emptyConversation(id),
						event,
					);
					// Streamed words change nothing that is kept: a reply is kept once it is finished.
					if (event.type !== "text-appended" && event.type !== "listening") {
						keep(storage, keys.conversation(id), settled(conversation));
					}
					onEvent(event);
				},
				onConnection,
			);
		},
	};
}

/** A client that shows what was kept and refuses everything else; undefined when nothing was kept yet. */
export function remembered(storage: Storage): EngineClient | undefined {
	const setup = recall<Setup>(storage, keys.setup);
	if (!setup) {
		return undefined;
	}
	// Kept by an older app, a library can lack what was added since.
	const library: Library = {
		...emptyLibrary,
		...recall<Partial<Library>>(storage, keys.library),
	};
	return {
		watchSetup: (onSetup, onConnection) => {
			onConnection("reconnecting");
			onSetup(setup);
			return noop;
		},
		watchLibrary: (onLibrary, onConnection) => {
			onConnection("reconnecting");
			onLibrary(library);
			return noop;
		},
		watchConversation(id, onEvent, onConnection) {
			onConnection("reconnecting");
			onEvent({
				type: "snapshot",
				conversation:
					recall<Conversation>(storage, keys.conversation(id)) ??
					emptyConversation(id),
			});
			return noop;
		},
		// Earlier chats are not kept on the phone: they open from the Mac.
		watchChats: (onChats, onConnection) => {
			onConnection("reconnecting");
			onChats([]);
			return noop;
		},
		send: async () => ({ ok: false, error: away }),
		addMaterial: async () => ({ ok: false, error: away }),
	};
}

/** Drops everything kept, for a phone that is no longer paired. */
export function forgetSeen(storage: Storage) {
	const kept = Array.from(
		{ length: storage.length },
		(_, index) => storage.key(index) ?? "",
	).filter((key) => key.startsWith("flawlezz.seen."));
	for (const key of kept) {
		storage.removeItem(key);
	}
}
