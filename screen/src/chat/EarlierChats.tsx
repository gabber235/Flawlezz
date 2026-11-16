import { useCallback, useEffect, useRef, useState } from "react";
import type { ChatSummary, Library } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ConversationPane } from "./ConversationPane.tsx";
import { useDismiss } from "./use-dismiss.ts";
import { noop } from "../noop.ts";

/** Follows the list of earlier chats; empty until the engine sent it. */
function useChats(client: EngineClient): readonly ChatSummary[] {
	const [chats, setChats] = useState<readonly ChatSummary[]>([]);
	useEffect(() => client.watchChats(setChats, noop), [client]);
	return chats;
}

/** "14:05". */
const clock = (at: number) =>
	new Date(at).toLocaleTimeString("en-GB", {
		hour: "2-digit",
		minute: "2-digit",
	});

/**
 * Top left of the main chat: the chats from earlier openings of the app, newest first, to
 * look back at. Hidden until there is one.
 */
export function EarlierChats({
	client,
	onOpen,
}: {
	client: EngineClient;
	onOpen: (chat: ChatSummary) => void;
}) {
	const chats = useChats(client);
	const [open, setOpen] = useState(false);
	const menu = useRef<HTMLDivElement>(null);
	useDismiss(
		open,
		useCallback(() => setOpen(false), []),
		menu,
	);
	if (chats.length === 0) {
		return null;
	}

	return (
		<div className="earlier" ref={menu}>
			<button
				className="earlier-chip"
				type="button"
				aria-expanded={open}
				onClick={() => setOpen((shown) => !shown)}
			>
				<svg viewBox="0 0 16 16" aria-hidden={true}>
					<circle cx="8" cy="8" r="6" />
					<path d="M8 4.5V8l2.5 1.5" />
				</svg>
				Earlier
			</button>
			{open ? (
				<div className="earlier-sheet" role="dialog" aria-label="Earlier chats">
					<p className="model-sheet-title">Earlier chats</p>
					{[...Map.groupBy(chats, (chat) => chatDay(chat.startedAt))].map(
						([day, those], group) => (
							<section
								key={day}
								className="earlier-day-group"
								style={{ "--index": Math.min(group, 6) } as React.CSSProperties}
							>
								<h3 className="earlier-day">{day}</h3>
								<ul className="earlier-list">
									{those.map((chat) => (
										<li key={chat.conversation}>
											<button
												className="earlier-row"
												type="button"
												onClick={() => {
													setOpen(false);
													onOpen(chat);
												}}
											>
												<span className="earlier-time">
													{clock(chat.startedAt)}
												</span>
												<span className="earlier-preview">{chat.preview}</span>
												<span className="earlier-turns">
													{chat.turns === 1
														? "1 message"
														: `${chat.turns} messages`}
												</span>
											</button>
										</li>
									))}
								</ul>
							</section>
						),
					)}
				</div>
			) : null}
		</div>
	);
}

/** "Today", "Yesterday", or "Wednesday 11 November" (with the year when it is not this year). */
export function chatDay(at: number, now = Date.now()): string {
	const day = (time: number) => new Date(time).toDateString();
	if (day(at) === day(now)) {
		return "Today";
	}
	if (day(at) === day(now - 86_400_000)) {
		return "Yesterday";
	}
	const date = new Date(at);
	const part = (options: Intl.DateTimeFormatOptions) =>
		date.toLocaleDateString("en-GB", options);
	const year =
		date.getFullYear() === new Date(now).getFullYear()
			? ""
			: ` ${date.getFullYear()}`;
	return `${part({ weekday: "long" })} ${date.getDate()} ${part({ month: "long" })}${year}`;
}

/** An earlier chat, read only, with the way back to today's. */
export function EarlierChat({
	client,
	chat,
	library,
	onBack,
}: {
	client: EngineClient;
	chat: ChatSummary;
	library: Library;
	onBack: () => void;
}) {
	return (
		<div className="chat place" data-place="earlier">
			<header className="chat-bar" data-tauri-drag-region={true}>
				<button
					className="earlier-chip earlier-back"
					type="button"
					onClick={onBack}
				>
					<svg viewBox="0 0 16 16" aria-hidden={true}>
						<path d="M10 3.5L5.5 8l4.5 4.5" />
					</svg>
					Today
				</button>
				<span
					className="chat-title earlier-title"
					data-tauri-drag-region={true}
				>
					{chatDay(chat.startedAt)}, {clock(chat.startedAt)}
				</span>
			</header>
			<ConversationPane
				client={client}
				conversationId={chat.conversation}
				library={library}
				readOnly={true}
			/>
		</div>
	);
}
