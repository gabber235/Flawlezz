import { useEffect, useState } from "react";
import { emptyLibrary, type Library } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { noop } from "../noop.ts";

/** Follows the learner's library for as long as the component is mounted. Empty until the engine sent it. */
export function useLibrary(client: EngineClient): Library {
	const [library, setLibrary] = useState<Library>(emptyLibrary);
	useEffect(() => client.watchLibrary(setLibrary, noop), [client]);
	return library;
}
