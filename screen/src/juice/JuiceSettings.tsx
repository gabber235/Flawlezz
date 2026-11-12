import { useId } from "react";
import { juice, useJuiceSettings, type JuiceSettings as Settings } from "./juice.ts";
import "./juice.css";

/** Two small switches in the menu: how big the celebrations are, and whether they make a sound. Kept per device. */
export function JuiceSettings() {
  const settings = useJuiceSettings();
  return (
    <div className="search-settings juice-settings">
      <Choice<Settings["juice"]>
        label="Celebrations"
        value={settings.juice}
        options={[
          ["full", "Full"],
          ["quiet", "Quiet"],
        ]}
        onChange={(value) => juice.change({ juice: value })}
      />
      <Choice<boolean>
        label="Sounds"
        value={settings.sound}
        options={[
          [true, "On"],
          [false, "Off"],
        ]}
        onChange={(value) => juice.change({ sound: value })}
      />
    </div>
  );
}

function Choice<T extends string | boolean>({ label, value, options, onChange }: { label: string; value: T; options: readonly (readonly [T, string])[]; onChange: (value: T) => void }) {
  const id = useId();
  return (
    <div className="juice-row">
      <p className="search-title" id={id}>
        {label}
      </p>
      <div className="juice-choice" role="radiogroup" aria-labelledby={id}>
        {options.map(([option, name]) => (
          <button key={String(option)} type="button" role="radio" aria-checked={option === value} onClick={() => onChange(option)}>
            {name}
          </button>
        ))}
      </div>
    </div>
  );
}
