import { useState } from "react";
import type { AiConnection } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "../connect/ModelPicker.tsx";

/** The tutor's model as one clear row; Change opens the full list of every account's models. */
export function TutorModel({ client, ai }: { client: EngineClient; ai: AiConnection }) {
  const [picking, setPicking] = useState(ai.model === undefined);
  const provider = ai.connected.find((p) => p.id === ai.model?.provider);

  return (
    <div className="settings-group">
      <div className="settings-row">
        <div className="settings-row-text">
          <p className="settings-row-note">The tutor thinks with</p>
          <p className="settings-model-name">{ai.model?.name ?? "No model yet"}</p>
          {provider && <p className="settings-row-note">on {provider.name}</p>}
        </div>
        {ai.model && (
          <button type="button" className="press-button press-quiet" aria-expanded={picking} onClick={() => setPicking(!picking)}>
            {picking ? "Done" : "Change"}
          </button>
        )}
      </div>
      {picking && (
        <div className="settings-model-picker">
          <ModelPicker
            providers={ai.connected}
            current={ai.model}
            onPick={(provider, model) => {
              void client.send({ type: "choose-model", provider, model });
              setPicking(false);
            }}
          />
        </div>
      )}
    </div>
  );
}
