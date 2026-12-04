/**
 * A stand in for the app's shell (Tauri), so the look tests see the screen as the Mac and iPhone
 * apps show it: voice, text size and the phone's link to the Mac only exist inside the shell.
 * `standInShell` runs in the page before the app loads (Playwright serializes it, so it may use
 * nothing from outside its own body); the test drives it through `globalThis.lookShell`.
 */

declare global {
	var lookShell: LookShell;
}

/** What the test sets up before the page loads. */
export interface ShellSetup {
	/** The engine to reach: the Mac asks the shell for it, the phone gets it over the link. */
	readonly engine: { readonly url: string; readonly token: string };
	/** Whether a recognizer is ready, so the screen offers to talk. */
	readonly voice: boolean;
	/** Where the phone's link starts: paired and connected, or never paired. */
	readonly link: "connected" | "unpaired";
}

/** What the test can do with the stand in, from `page.evaluate`. */
export interface LookShell {
	/** Sends a shell event to the screen, as the shell does (`voice-heard`, `link-state`, ...). */
	emit: (event: string, payload: unknown) => void;
	/** Sets where the phone's link to the Mac stands, and tells the screen. */
	link: (state: "connected" | "connecting" | "away" | "slow") => void;
	/** The zoom the screen last asked the window for. */
	zoom: number;
}

export function standInShell({ engine, voice, link }: ShellSetup): void {
	const callbacks = new Map<number, (message: unknown) => void>();
	const listening = new Map<number, string>();
	let nextId = 1;
	const mac = "MacBook Pro";
	const connected = { state: "connected", mac, ...engine, slow: false };
	let linkState: unknown =
		link === "connected" ? connected : { state: "unpaired" };
	const linkStates = {
		connected,
		slow: { ...connected, slow: true },
		connecting: { state: "connecting", mac },
		away: { state: "away", mac },
	};

	const emit = (event: string, payload: unknown) => {
		for (const [id, name] of listening) {
			if (name === event) {
				callbacks.get(id)?.({ event, id, payload });
			}
		}
	};
	// A fixed stand in for the QR code: a grid of squares, the same every run.
	const cells = Array.from({ length: 21 * 21 }, (_, index) =>
		(index * 7 + (index % 5)) % 3 === 0
			? `M${index % 21} ${Math.floor(index / 21)}h1v1h-1z`
			: "",
	).join("");
	const pairingPicture = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 21 21"><path fill="currentColor" d="${cells}"/></svg>`;
	const recognizer = {
		id: "apple",
		name: "Apple speech",
		note: "Built into the Mac, nothing to download.",
		available: true,
		ready: true,
		chosen: true,
		languages: "English and Dutch",
	};

	// What the shell answers each command with; anything else resolves empty, as a command with no reply does.
	const answers: Record<string, (args: Record<string, unknown>) => unknown> = {
		// biome-ignore lint/style/useNamingConvention: Tauri command names are snake case
		engine_address: () => engine,
		// The shell serves the visual frame's host page on its own scheme; here the stage serves
		// the same page beside the screen.
		// biome-ignore lint/style/useNamingConvention: Tauri command names are snake case
		visual_frame_address: () => "/visual-frame.html",
		// biome-ignore lint/style/useNamingConvention: Tauri command names are snake case
		link_state: () => linkState,
		// biome-ignore lint/style/useNamingConvention: Tauri command names are snake case
		voice_recognizers: () => (voice ? [recognizer] : []),
		phones: () => [],
		// biome-ignore lint/style/useNamingConvention: Tauri command names are snake case
		phone_offer: () => ({
			// biome-ignore lint/security/noSecrets: a made up pairing code, not a secret
			code: "flawlezz://pair?mac=MacBook%20Pro&code=look-test",
			svg: pairingPicture,
			expiresInSeconds: 300,
		}),
		"plugin:webview|set_webview_zoom": (args) => {
			shell.zoom = Number(args.value);
		},
	};

	const shell: LookShell = {
		emit,
		link(state) {
			linkState = linkStates[state];
			emit("link-state", linkState);
		},
		zoom: 1,
	};

	Object.assign(globalThis, {
		isTauri: true,
		lookShell: shell,
		// biome-ignore lint/style/useNamingConvention: the name Tauri's own scripts look for
		__TAURI_INTERNALS__: {
			metadata: {
				currentWindow: { label: "main" },
				currentWebview: { windowLabel: "main", label: "main" },
			},
			transformCallback(callback: (message: unknown) => void) {
				const id = nextId++;
				callbacks.set(id, callback);
				return id;
			},
			invoke(command: string, args: Record<string, unknown> = {}) {
				if (command === "plugin:event|listen") {
					const id = Number(args.handler);
					listening.set(id, String(args.event));
					return Promise.resolve(id);
				}
				if (command === "plugin:event|unlisten") {
					listening.delete(Number(args.eventId));
					return Promise.resolve();
				}
				return Promise.resolve(answers[command]?.(args) ?? null);
			},
		},
		// biome-ignore lint/style/useNamingConvention: the name Tauri's own scripts look for
		__TAURI_EVENT_PLUGIN_INTERNALS__: {
			unregisterListener: (_event: string, id: number) => callbacks.delete(id),
		},
	});
}
