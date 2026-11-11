import { useEffect, useState } from "react";
import type { Setup } from "@flawlezz/protocol";
import type { Connection, EngineClient } from "../engine/client.ts";

export interface SetupView {
  /** Undefined until the engine sent it. */
  readonly setup?: Setup;
  readonly connection: Connection;
}

/** Follows the engine's setup for as long as the component is mounted. */
export function useSetup(client: EngineClient): SetupView {
  const [view, setView] = useState<SetupView>({ connection: "connecting" });
  useEffect(
    () =>
      client.watchSetup(
        (setup) => {
          setView((current) => ({ ...current, setup }));
        },
        (connection) => setView((current) => ({ ...current, connection })),
      ),
    [client],
  );
  return view;
}
