import { useMemo, useState } from "react";
import type { ModelOption } from "@flawlezz/protocol";

interface ModelPickerProps {
  readonly models: readonly ModelOption[];
  readonly current?: string;
  readonly onPick: (model: string) => void;
}

/** A searchable list of a provider's models. Some providers offer hundreds. */
export function ModelPicker({ models, current, onPick }: ModelPickerProps) {
  const [query, setQuery] = useState("");
  const shown = useMemo(() => {
    const words = query.toLowerCase().split(/\s+/).filter(Boolean);
    return models.filter((m) => words.every((w) => `${m.name} ${m.id}`.toLowerCase().includes(w)));
  }, [models, query]);

  return (
    <div className="model-picker">
      <input className="field" value={query} onChange={(event) => setQuery(event.target.value)} placeholder={`Search ${models.length} models`} aria-label="Search models" autoFocus />
      <ul className="model-items" role="listbox" aria-label="Models">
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
