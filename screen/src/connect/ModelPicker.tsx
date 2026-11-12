import { useEffect, useMemo, useRef, useState } from "react";
import type { ModelOption } from "@flawlezz/protocol";

interface ModelPickerProps {
  readonly models: readonly ModelOption[];
  readonly current?: string;
  readonly onPick: (model: string) => void;
}

/** A searchable list of a provider's models. Some providers offer hundreds; the chosen one is scrolled into view, and the search takes focus only while none is chosen. */
export function ModelPicker({ models, current, onPick }: ModelPickerProps) {
  const [query, setQuery] = useState("");
  const shown = useMemo(() => {
    const words = query.toLowerCase().split(/\s+/).filter(Boolean);
    return models.filter((m) => words.every((w) => `${m.name} ${m.id}`.toLowerCase().includes(w)));
  }, [models, query]);
  const list = useRef<HTMLUListElement>(null);

  useEffect(() => {
    // Scrolls only the list, never the page around it.
    const box = list.current;
    const chosen = box?.querySelector<HTMLElement>('[aria-selected="true"]');
    if (box && chosen) box.scrollTop = chosen.offsetTop - box.offsetTop - (box.clientHeight - chosen.offsetHeight) / 2;
  }, [current]);

  return (
    <div className="model-picker">
      <input className="field" value={query} onChange={(event) => setQuery(event.target.value)} placeholder={`Search ${models.length} models`} aria-label="Search models" autoFocus={current === undefined} />
      <ul ref={list} className="model-items" role="listbox" aria-label="Models">
        {shown.slice(0, 200).map((model) => (
          <li key={model.id}>
            <button role="option" aria-selected={model.id === current} className="model-item" onClick={() => onPick(model.id)}>
              <span>{model.name}</span>
              <span className="model-id">{model.id}</span>
            </button>
          </li>
        ))}
        {shown.length === 0 && <li className="connect-hint provider-none">No model matches “{query}”.</li>}
      </ul>
    </div>
  );
}
