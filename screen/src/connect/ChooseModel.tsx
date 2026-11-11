import type { AiConnection } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "./ModelPicker.tsx";
import "./connect.css";

/** Shown once after connecting a provider that has no default tutor model. */
export function ChooseModel({ client, ai }: { client: EngineClient; ai: Extract<AiConnection, { status: "connected" }> }) {
  return (
    <div className="connect" data-tauri-drag-region>
      <main className="connect-card">
        <h1 className="connect-title">Pick the tutor's model</h1>
        <p className="connect-lead">{ai.providerName} is connected. Choose the model your tutor thinks with; you can change it later.</p>
        <section className="connect-step">
          <ModelPicker models={ai.models} onPick={(model) => void client.send({ type: "choose-model", model })} />
        </section>
        <p className="connect-privacy">
          Wrong provider?{" "}
          <button className="text-button" onClick={() => void client.send({ type: "disconnect" })}>
            Disconnect
          </button>
        </p>
      </main>
    </div>
  );
}
