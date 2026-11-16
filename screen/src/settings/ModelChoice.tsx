import { useState } from "react";
import type { AiConnection, ModelRole } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "../connect/ModelPicker.tsx";

const lead: Readonly<Record<ModelRole, string>> = {
  tutor: "The tutor thinks with",
  background: "While you talk, quick help runs on",
};

/** One model the app uses, as one clear row; Change opens the full list of every account's models. */
export function ModelChoice({ client, ai, role }: { client: EngineClient; ai: AiConnection; role: ModelRole }) {
  const current = role === "tutor" ? ai.model : ai.background;
  const automatic = role === "background" && ai.background?.automatic === true;
  const [picking, setPicking] = useState(role === "tutor" && current === undefined);
  const provider = ai.connected.find((p) => p.id === current?.provider);

  return (
    <div className="settings-group">
      <div className="settings-row">
        <div className="settings-row-text">
          <p className="settings-row-note">{lead[role]}</p>
          <p className="settings-model-name">{current?.name ?? "No model yet"}</p>
          {provider && (
            <p className="settings-row-note">
              on {provider.name}
              {automatic && ", picked by the app"}
            </p>
          )}
        </div>
        {current && (
          <button type="button" className="press-button press-quiet" aria-expanded={picking} onClick={() => setPicking(!picking)}>
            {picking ? "Done" : "Change"}
          </button>
        )}
      </div>
      {picking && (
        <div className="settings-model-picker">
          {role === "background" && !automatic && (
            <button
              type="button"
              className="text-button"
              onClick={() => {
                void client.send({ type: "reset-background-model" });
                setPicking(false);
              }}
            >
              Let the app pick a fast model
            </button>
          )}
          <ModelPicker
            providers={ai.connected}
            current={current}
            onPick={(provider, model) => {
              void client.send({ type: "choose-model", provider, model, role });
              setPicking(false);
            }}
          />
        </div>
      )}
    </div>
  );
}
