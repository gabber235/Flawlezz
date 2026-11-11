import { useEffect, useState } from "react";
import { mainConversation } from "@flawlezz/protocol";
import { Chat } from "./chat/Chat.tsx";
import { engineAddress, engineClient, type EngineClient } from "./engine/client.ts";

type Startup = { state: "starting" } | { state: "ready"; client: EngineClient } | { state: "failed"; message: string };

export function App() {
  const [startup, setStartup] = useState<Startup>({ state: "starting" });

  useEffect(() => {
    engineAddress().then(
      (address) => setStartup({ state: "ready", client: engineClient(address) }),
      (error: unknown) => setStartup({ state: "failed", message: error instanceof Error ? error.message : String(error) }),
    );
  }, []);

  switch (startup.state) {
    case "starting":
      return <div className="startup" data-tauri-drag-region />;
    case "failed":
      return (
        <div className="startup" data-tauri-drag-region>
          <p className="startup-message">Flawlezz couldn't start its engine.</p>
          <p className="startup-detail">{startup.message}</p>
        </div>
      );
    case "ready":
      return <Chat client={startup.client} conversationId={mainConversation} />;
  }
}
