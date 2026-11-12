import { useEffect, useState, type ReactNode } from "react";
import type { SearchEngineId, SearchEngineOption, SearchSetup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { openInBrowser } from "../platform.ts";
import "./search.css";

/** `summary`: one line that opens into the choices, for small menus. `page`: the choices, open, under a heading of the settings page. */
export type SettingsLayout = "summary" | "page";

/**
 * How the tutor searches the web: one quiet line naming the engine in use, which opens into
 * the choices. An engine that needs a key takes it right in its row, and is tried before it is kept.
 */
export function SearchSettings({ client, search, layout = "summary" }: { client: EngineClient; search: SearchSetup; layout?: SettingsLayout }) {
  const [opened, setOpen] = useState(false);
  const open = layout === "page" || opened;
  const [adding, setAdding] = useState<SearchEngineId>();
  const using = search.engines.find((e) => e.id === search.using);

  return (
    <div className="search-settings">
      {layout === "summary" && (
        <div className="search-summary">
          <p className="search-title">Web search</p>
          <button className="text-button search-change" type="button" aria-expanded={open} onClick={() => setOpen(!open)}>
            {open ? "Done" : "Change"}
          </button>
        </div>
      )}
      {!open && (
        <p className="search-using">
          Searching with <strong>{using?.name}</strong>
          {search.chosen === "auto" && <span className="search-soft"> (auto)</span>}
        </p>
      )}
      {open && (
        <ul className="search-engines" role="radiogroup" aria-label="Web search">
          <li>
            <EngineRow name="Auto" note={`The best one that is ready. Now: ${using?.name}.`} chosen={search.chosen === "auto"} onChoose={() => void client.send({ type: "choose-search", engine: "auto" })} />
          </li>
          {search.engines.map((engine) => (
            <li key={engine.id}>
              <EngineRow
                name={engine.name}
                note={engine.ready || engine.needs !== "openrouter" ? engine.note : "Works when the tutor is connected to OpenRouter."}
                chosen={search.chosen === engine.id}
                onChoose={engine.ready ? () => void client.send({ type: "choose-search", engine: engine.id }) : undefined}
                action={
                  engine.needs !== "key" ? undefined : engine.ready ? (
                    <button className="text-button search-action" type="button" onClick={() => void client.send({ type: "forget-search-key", engine: engine.id })}>
                      Forget key
                    </button>
                  ) : (
                    adding !== engine.id && (
                      <button className="text-button search-action" type="button" onClick={() => setAdding(engine.id)}>
                        Add key
                      </button>
                    )
                  )
                }
              />
              {adding === engine.id && !engine.ready && <KeyField client={client} engine={engine} search={search} onDone={() => setAdding(undefined)} />}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

/** One choice in a quiet settings list: a radio row with a note, and an optional action beside it. */
export function EngineRow({ name, note, chosen, onChoose, action }: { name: string; note: string; chosen: boolean; onChoose?: () => void; action?: ReactNode }) {
  return (
    <div className="search-engine" data-chosen={chosen || undefined} data-disabled={!onChoose || undefined}>
      <button className="search-engine-pick" type="button" role="radio" aria-checked={chosen} disabled={!onChoose} onClick={onChoose}>
        <span className="search-dot" aria-hidden />
        <span className="search-engine-text">
          <span className="search-engine-name">{name}</span>
          <span className="search-soft">{note}</span>
        </span>
      </button>
      {action}
    </div>
  );
}

/** A key, pasted and tried with one search; the engine says whether it worked. */
function KeyField({ client, engine, search, onDone }: { client: EngineClient; engine: SearchEngineOption; search: SearchSetup; onDone: () => void }) {
  const [key, setKey] = useState("");
  const checking = search.checking === engine.id;
  const [tried, setTried] = useState(false);
  // The row closes once the key is kept.
  useEffect(() => {
    if (engine.ready) onDone();
  }, [engine.ready, onDone]);

  return (
    <form
      className="search-key"
      onSubmit={(event) => {
        event.preventDefault();
        if (!key.trim() || checking) return;
        setTried(true);
        void client.send({ type: "set-search-key", engine: engine.id, key });
      }}
    >
      <div className="search-key-row">
        <input className="field" type="password" value={key} onChange={(event) => setKey(event.target.value)} placeholder={`${engine.name} key`} aria-label={`${engine.name} key`} autoFocus disabled={checking} />
        <button className="press-button search-key-save" type="submit" disabled={!key.trim() || checking}>
          {checking ? "Trying" : "Save"}
        </button>
      </div>
      {tried && search.problem && !checking ? (
        <p className="search-problem" role="alert">
          {search.problem}
        </p>
      ) : (
        engine.keyUrl && (
          <button className="text-button search-get" type="button" onClick={() => void openInBrowser(engine.keyUrl!)}>
            Get a key on {new URL(engine.keyUrl).hostname.replace(/^(www|app|dashboard|api-dashboard)\./, "")}
          </button>
        )
      )}
    </form>
  );
}
