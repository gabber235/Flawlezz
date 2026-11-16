import { invoke, isTauri } from "@tauri-apps/api/core";
import type {
	ChatsEvent,
	ChatSummary,
	Command,
	CommandErrorCode,
	ConversationEvent,
	ConversationId,
	Device,
	Library,
	LibraryEvent,
	MaterialId,
	Setup,
	SetupEvent,
} from "@flawlezz/protocol";

const retryDelays = [250, 500, 1000, 2000, 5000];

/** Where the engine listens, and the token it requires. */
export interface EngineAddress {
	readonly url: string;
	readonly token: string;
}

export type Connection = "connecting" | "connected" | "reconnecting";

/** Why a command did not run: the engine refused it, or could not be reached at all. */
export interface SendFailure {
	readonly code: CommandErrorCode | "unreachable";
	readonly message: string;
}

export type ConnectionListener = (connection: Connection) => void;

export interface EngineClient {
	/**
	 * Follows a conversation: every event goes to `onEvent`, starting with a snapshot.
	 * Reconnects by itself after a drop; the fresh snapshot replaces stale state.
	 * Returns the function that stops following.
	 */
	watchConversation: (
		id: ConversationId,
		onEvent: (event: ConversationEvent) => void,
		onConnection: ConnectionListener,
	) => () => void;
	/** Follows the setup, starting with the current one, reconnecting like `watchConversation`. */
	watchSetup: (
		onSetup: (setup: Setup) => void,
		onConnection: ConnectionListener,
	) => () => void;
	/** Follows the library, starting with the current one, reconnecting like `watchConversation`. */
	watchLibrary: (
		onLibrary: (library: Library) => void,
		onConnection: ConnectionListener,
	) => () => void;
	/** Follows the list of earlier chats, newest first. */
	watchChats: (
		onChats: (chats: readonly ChatSummary[]) => void,
		onConnection: ConnectionListener,
	) => () => void;
	send: (
		command: Command,
	) => Promise<{ ok: true } | { ok: false; error: SendFailure }>;
	/** Adds a file the learner dropped into a conversation; the engine reads it in the background. */
	addMaterial: (
		id: ConversationId,
		file: File,
	) => Promise<
		{ ok: true; material: MaterialId } | { ok: false; error: SendFailure }
	>;
}

/**
 * Finds the engine. Inside the app the shell knows it; in a plain browser (development,
 * tests) it comes from `?engine=<url>&token=<token>`.
 */
export function engineAddress(): Promise<EngineAddress> {
	if (isTauri()) {
		return invoke<EngineAddress>("engine_address");
	}
	const params = new URLSearchParams(location.search);
	const url = params.get("engine");
	const token = params.get("token");
	if (!(url && token)) {
		return Promise.reject(
			new Error(
				// biome-ignore lint/security/noSecrets: a help message that names the address parameters, not a secret
				"Open this page from the app, or add ?engine=<url>&token=<token> to the address.",
			),
		);
	}
	return Promise.resolve({ url, token });
}

/** A client for the engine at `address`; `device` tells the engine (and so the tutor) where the learner is. */
export function engineClient(
	{ url, token }: EngineAddress,
	device: Device = "mac",
): EngineClient {
	const headers = {
		authorization: `Bearer ${token}`,
		"x-flawlezz-device": device,
	};

	/**
	 * Follows the event stream at `path` until stopped. Uses EventSource, which hands over each
	 * event as it arrives; WebKit's fetch streams hold the newest bytes back until more follow.
	 * EventSource cannot send headers, so the token goes in the address (the engine allows that
	 * for streams only). After an error the stream is opened again with growing delays.
	 */
	function follow<T>(
		path: string,
		onEvent: (event: T) => void,
		onConnection: ConnectionListener,
	): () => void {
		let source: EventSource | undefined;
		let retry: ReturnType<typeof setTimeout> | undefined;
		let attempt = 0;
		let stopped = false;

		const open = () => {
			onConnection(attempt === 0 ? "connecting" : "reconnecting");
			const address = new URL(`${url}${path}`);
			address.searchParams.set("token", token);
			source = new EventSource(address);
			source.onopen = () => onConnection("connected");
			source.onmessage = (message) => {
				attempt = 0;
				onEvent(JSON.parse(message.data as string) as T);
			};
			source.onerror = () => {
				source?.close();
				if (stopped) {
					return;
				}
				onConnection("reconnecting");
				retry = setTimeout(
					open,
					retryDelays[Math.min(attempt++, retryDelays.length - 1)],
				);
			};
		};
		open();
		return () => {
			stopped = true;
			clearTimeout(retry);
			source?.close();
		};
	}

	return {
		watchConversation: (id, onEvent, onConnection) =>
			follow(
				`/conversations/${encodeURIComponent(id)}/events`,
				onEvent,
				onConnection,
			),
		watchSetup: (onSetup, onConnection) =>
			follow<SetupEvent>(
				"/setup/events",
				(event) => onSetup(event.setup),
				onConnection,
			),
		watchLibrary: (onLibrary, onConnection) =>
			follow<LibraryEvent>(
				"/library/events",
				(event) => onLibrary(event.library),
				onConnection,
			),
		watchChats: (onChats, onConnection) =>
			follow<ChatsEvent>(
				"/chats/events",
				(event) => onChats(event.chats),
				onConnection,
			),

		send: (command) =>
			post(
				"/commands",
				{ "content-type": "application/json" },
				JSON.stringify(command),
			),

		addMaterial: (id, file) =>
			post<{ material: MaterialId }>(
				`/materials?conversation=${encodeURIComponent(id)}`,
				{
					"content-type": file.type || "application/octet-stream",
					"x-file-name": encodeURIComponent(file.name),
				},
				file,
			),
	};

	/** Posts to the engine and reads its answer: its body when it accepted, its error when not. */
	async function post<T extends object = object>(
		path: string,
		extra: Record<string, string>,
		body: BodyInit,
	): Promise<({ ok: true } & T) | { ok: false; error: SendFailure }> {
		try {
			const response = await fetch(`${url}${path}`, {
				method: "POST",
				headers: { ...headers, ...extra },
				body,
			});
			const answer = (await response.json().catch(() => undefined)) as
				| (T & { error?: SendFailure })
				| undefined;
			if (response.ok) {
				return { ...(answer as T), ok: true };
			}
			return {
				ok: false,
				error: answer?.error ?? {
					code: "unreachable",
					message: `engine answered ${response.status}`,
				},
			};
		} catch (error) {
			return {
				ok: false,
				error: {
					code: "unreachable",
					message: error instanceof Error ? error.message : String(error),
				},
			};
		}
	}
}
