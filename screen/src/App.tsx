import { useEffect, useRef, useState } from "react";
import { ChooseModel } from "./connect/ChooseModel.tsx";
import { Connect } from "./connect/Connect.tsx";
import { useSetup } from "./connect/use-setup.ts";
import { engineAddress, engineClient, type EngineClient } from "./engine/client.ts";
import { bringToFront } from "./platform.ts";
import { Study } from "./Study.tsx";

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
      return <Home client={startup.client} />;
  }
}

/** Connect first; once connected, studying. */
function Home({ client }: { client: EngineClient }) {
  const { setup } = useSetup(client);
  const status = setup?.ai.status;
  const signingInWithBrowser = setup?.ai.status === "unconnected" && setup.ai.signIn?.method === "account";

  // After signing in through the browser, the app comes back to the front by itself.
  const wasInBrowser = useRef(false);
  useEffect(() => {
    if (status === "connected" && wasInBrowser.current) void bringToFront();
    wasInBrowser.current = signingInWithBrowser;
  }, [status, signingInWithBrowser]);

  if (!setup) return <div className="startup" data-tauri-drag-region />;
  if (setup.ai.status === "unconnected") return <Connect client={client} providers={setup.providers} ai={setup.ai} search={setup.search} />;
  if (!setup.ai.model) return <ChooseModel client={client} ai={setup.ai} />;
  return <Study client={client} ai={setup.ai} search={setup.search} />;
}
