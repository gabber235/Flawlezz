import { useEffect, useRef, useState } from "react";
import type { AiConnection, ConnectedProvider, ProviderOption } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ProviderSignIn } from "../connect/Connect.tsx";
import { device } from "../phone/link.ts";
import "../connect/connect.css";

/** The AI accounts the tutor can use: each with a way to disconnect it, and adding another. */
export function TutorProviders({ client, offered, ai }: { client: EngineClient; offered: readonly ProviderOption[]; ai: AiConnection }) {
  const [adding, setAdding] = useState(false);
  const addable = offered.filter((p) => !ai.connected.some((c) => c.id === p.id));
  // A sign in runs for the whole app, so one started elsewhere shows here too.
  const open = adding || ai.signIn !== undefined;

  // A provider that finished connecting closes the list it was picked from.
  const count = useRef(ai.connected.length);
  useEffect(() => {
    if (ai.connected.length > count.current) setAdding(false);
    count.current = ai.connected.length;
  }, [ai.connected.length]);

  return (
    <div className="settings-group">
      <p className="settings-group-title">AI accounts</p>
      <ul className="settings-list">
        {ai.connected.map((provider) => (
          <ProviderRow key={provider.id} provider={provider} usedByTutor={ai.model?.provider === provider.id} onDisconnect={() => void client.send({ type: "disconnect", provider: provider.id })} />
        ))}
      </ul>
      {device === "phone" ? (
        <p className="settings-row-note">Add AI accounts on your Mac.</p>
      ) : open ? (
        <div className="settings-add">
          <div className="settings-add-head">
            <p className="settings-row-title">Add an AI account</p>
            {!ai.signIn && (
              <button type="button" className="text-button" onClick={() => setAdding(false)}>
                Close
              </button>
            )}
          </div>
          <ProviderSignIn client={client} providers={addable} ai={ai} start="list" />
        </div>
      ) : (
        addable.length > 0 && (
          <button type="button" className="press-button press-quiet settings-add-button" onClick={() => setAdding(true)}>
            Add an AI account
          </button>
        )
      )}
    </div>
  );
}

/** One connected account. Disconnecting forgets its key, so it asks once more first. */
function ProviderRow({ provider, usedByTutor, onDisconnect }: { provider: ConnectedProvider; usedByTutor: boolean; onDisconnect: () => void }) {
  const [confirming, setConfirming] = useState(false);
  return (
    <li className="settings-provider" data-confirming={confirming || undefined}>
      <span className="settings-provider-text">
        <span className="settings-row-title">{provider.name}</span>
        <span className="settings-row-note">{confirming ? "Its key is forgotten on this Mac. Your chats stay." : usedByTutor ? "The tutor's model is here" : `${provider.models.length} models`}</span>
      </span>
      {confirming ? (
        <span className="settings-provider-actions">
          <button type="button" className="text-button" onClick={() => setConfirming(false)}>
            Keep
          </button>
          <button type="button" className="text-button settings-danger" onClick={onDisconnect}>
            Disconnect
          </button>
        </span>
      ) : (
        <button type="button" className="text-button" aria-label={`Disconnect ${provider.name}`} onClick={() => setConfirming(true)}>
          Disconnect
        </button>
      )}
    </li>
  );
}
