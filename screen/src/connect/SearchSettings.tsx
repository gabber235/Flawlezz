import { useEffect, useState, type ReactNode } from "react";
import type {
	SearchEngineId,
	SearchEngineOption,
	SearchSetup,
} from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { openInBrowser } from "../platform.ts";
import { ConfirmButton } from "../settings/ConfirmButton.tsx";
import { radioKeys } from "../settings/radio.ts";
import "./search.css";

/** The part of a sign up page's host name that only says it is the web app or dashboard. */
const appSubdomain = /^(www|app|dashboard|api-dashboard)\./;

/** A key, pasted and tried with one search; the engine says whether it worked. */
function KeyField({
	client,
	engine,
	search,
	onDone,
}: {
	client: EngineClient;
	engine: SearchEngineOption;
	search: SearchSetup;
	onDone: () => void;
}) {
	const [key, setKey] = useState("");
	const checking = search.checking === engine.id;
	const [tried, setTried] = useState(false);
	const { keyUrl } = engine;
	// The row closes once the key is kept.
	useEffect(() => {
		if (engine.ready) {
			onDone();
		}
	}, [engine.ready, onDone]);

	return (
		<form
			className="search-key"
			onSubmit={(event) => {
				event.preventDefault();
				if (!key.trim() || checking) {
					return;
				}
				setTried(true);
				client.send({ type: "set-search-key", engine: engine.id, key });
			}}
		>
			<div className="search-key-row">
				<input
					className="field"
					type="password"
					value={key}
					onChange={(event) => setKey(event.target.value)}
					placeholder={`${engine.name} key`}
					aria-label={`${engine.name} key`}
					// biome-ignore lint/a11y/noAutofocus: The key form opens on the learner's request, and the key field is where they type next.
					autoFocus={true}
					disabled={checking}
				/>
				<button
					className="press-button search-key-save"
					type="submit"
					disabled={!key.trim() || checking}
				>
					{checking ? "Trying" : "Save"}
				</button>
			</div>
			{tried && search.problem && !checking ? (
				<p className="search-problem" role="alert">
					{search.problem}
				</p>
			) : (
				keyUrl && (
					<button
						className="text-button search-get"
						type="button"
						onClick={() => openInBrowser(keyUrl)}
					>
						Get a key on {new URL(keyUrl).hostname.replace(appSubdomain, "")}
					</button>
				)
			)}
		</form>
	);
}

/** `summary`: one line that opens into the choices, for small menus. `page`: the choices, open, under a heading of the settings page. */
export type SettingsLayout = "summary" | "page";

/**
 * How the tutor searches the web: one quiet line naming the engine in use, which opens into
 * the choices. An engine that needs a key takes it right in its row, and is tried before it is kept.
 */
export function SearchSettings({
	client,
	search,
	layout = "summary",
}: {
	client: EngineClient;
	search: SearchSetup;
	layout?: SettingsLayout;
}) {
	const [opened, setOpen] = useState(false);
	const open = layout === "page" || opened;
	const [adding, setAdding] = useState<SearchEngineId>();
	const using = search.engines.find((e) => e.id === search.using);
	// On the page, engines that cannot search yet wait below the choices, each with what it needs.
	const ready = search.engines.filter((e) => e.ready);
	const more = search.engines.filter((e) => !e.ready);

	return (
		<div className="search-settings">
			{layout === "summary" && (
				<div className="search-summary">
					<p className="search-title">Web search</p>
					<button
						className="text-button search-change"
						type="button"
						aria-expanded={open}
						onClick={() => setOpen(!open)}
					>
						{open ? "Done" : "Change"}
					</button>
				</div>
			)}
			{!open && (
				<p className="search-using">
					Searching with <strong>{using?.name}</strong>
					{search.chosen === "auto" && (
						<span className="search-soft"> (auto)</span>
					)}
				</p>
			)}
			{open ? (
				<>
					<div
						className="search-engines"
						role="radiogroup"
						aria-label="Web search"
						onKeyDown={radioKeys}
					>
						<div>
							<EngineRow
								name="Auto"
								note={`The best one that is ready. Now: ${using?.name}.`}
								chosen={search.chosen === "auto"}
								onChoose={() =>
									client.send({ type: "choose-search", engine: "auto" })
								}
							/>
						</div>
						{(layout === "page" ? ready : search.engines).map((engine) => (
							<div key={engine.id}>{engineItem(engine)}</div>
						))}
					</div>
					{layout === "page" && more.length > 0 && (
						<>
							<p className="settings-group-title search-more">More engines</p>
							<ul className="search-engines">
								{more.map((engine) => (
									<li key={engine.id}>{engineItem(engine)}</li>
								))}
							</ul>
						</>
					)}
				</>
			) : null}
		</div>
	);

	/** For an engine that needs a key: forget it once kept, or add one. */
	function keyAction(engine: SearchEngineOption) {
		if (engine.needs !== "key") {
			return;
		}
		if (engine.ready) {
			return (
				<ConfirmButton
					label="Forget key"
					question={`Forget the ${engine.name} key?`}
					onConfirm={() =>
						client.send({ type: "forget-search-key", engine: engine.id })
					}
				/>
			);
		}
		return (
			adding !== engine.id && (
				<button
					className="text-button search-action"
					type="button"
					onClick={() => setAdding(engine.id)}
				>
					Add key
				</button>
			)
		);
	}

	function engineItem(engine: SearchEngineOption) {
		const note =
			engine.ready || engine.needs !== "openrouter"
				? engine.note
				: "Works when OpenRouter is connected.";
		const action = keyAction(engine);
		return (
			<>
				{layout === "page" && !engine.ready ? (
					// Not a choice yet: what it is and what it needs.
					<div className="search-engine search-offer">
						<span className="search-engine-text">
							<span className="search-engine-name">{engine.name}</span>
							<span className="search-soft">{note}</span>
						</span>
						{action}
					</div>
				) : (
					<EngineRow
						name={engine.name}
						note={note}
						chosen={search.chosen === engine.id}
						onChoose={
							engine.ready
								? () =>
										client.send({
											type: "choose-search",
											engine: engine.id,
										})
								: undefined
						}
						action={action}
					/>
				)}
				{adding === engine.id && !engine.ready && (
					<KeyField
						client={client}
						engine={engine}
						search={search}
						onDone={() => setAdding(undefined)}
					/>
				)}
			</>
		);
	}
}

/** One choice in a quiet settings list: a radio row with a note, and an optional action beside it. */
export function EngineRow({
	name,
	note,
	chosen,
	onChoose,
	action,
}: {
	name: string;
	note: string;
	chosen: boolean;
	onChoose?: (() => void) | undefined;
	action?: ReactNode;
}) {
	return (
		<div
			className="search-engine"
			data-chosen={chosen || undefined}
			data-disabled={!onChoose || undefined}
		>
			{/* biome-ignore lint/a11y/useSemanticElements: a choice drawn as a button, with radioKeys for the arrow keys; a native radio input would change how WebKit focuses and picks it */}
			<button
				className="search-engine-pick"
				type="button"
				role="radio"
				aria-checked={chosen}
				disabled={!onChoose}
				tabIndex={chosen ? 0 : -1}
				onClick={onChoose}
			>
				<span className="search-dot" aria-hidden={true} />
				<span className="search-engine-text">
					<span className="search-engine-name">{name}</span>
					<span className="search-soft">{note}</span>
				</span>
			</button>
			{action}
		</div>
	);
}
