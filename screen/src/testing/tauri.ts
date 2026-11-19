/**
 * A stand in for the Tauri shell: `isTauri()` is true, every command goes to `answer`, and the
 * test emits shell events by hand. Event subscriptions resolve when the test lets them, so a
 * listener given up before the shell confirmed it can be tested. `restore` puts the globals back.
 */
export function fakeTauri(answer: (command: string, args: unknown) => unknown) {
	const names = [
		"window",
		"isTauri",
		"__TAURI_INTERNALS__",
		"__TAURI_EVENT_PLUGIN_INTERNALS__",
	];
	const saved = names.map(
		(name) =>
			[name, Object.getOwnPropertyDescriptor(globalThis, name)] as const,
	);
	const callbacks = new Map<number, (data: unknown) => void>();
	const listening = new Map<number, string>();
	const heldListens: (() => void)[] = [];
	let holding = false;
	let nextId = 1;
	const commands: { command: string; args: unknown }[] = [];

	Object.assign(globalThis, {
		window: globalThis,
		isTauri: true,
		// biome-ignore lint/style/useNamingConvention: the global the Tauri API reads, named by Tauri.
		__TAURI_INTERNALS__: {
			transformCallback: (callback: (data: unknown) => void) => {
				const id = nextId++;
				callbacks.set(id, callback);
				return id;
			},
			invoke: (command: string, args: Record<string, unknown>) => {
				if (command === "plugin:event|listen") {
					const id = args.handler as number;
					const confirm = () => listening.set(id, args.event as string);
					if (!holding) {
						confirm();
						return Promise.resolve(id);
					}
					return new Promise((resolve) =>
						heldListens.push(() => {
							confirm();
							resolve(id);
						}),
					);
				}
				if (command === "plugin:event|unlisten") {
					listening.delete(args.eventId as number);
					return Promise.resolve();
				}
				commands.push({ command, args });
				return Promise.resolve().then(() => answer(command, args));
			},
		},
		// biome-ignore lint/style/useNamingConvention: the global the Tauri event API reads, named by Tauri.
		__TAURI_EVENT_PLUGIN_INTERNALS__: {
			unregisterListener: (_event: string, id: number) => callbacks.delete(id),
		},
	});

	return {
		/** Every command sent, in order, without the event plumbing. */
		commands,
		emit(event: string, payload: unknown) {
			for (const [id, name] of listening) {
				if (name === event) {
					callbacks.get(id)?.({ event, id, payload });
				}
			}
		},
		/** How many listeners the shell holds for `event`. */
		listeners: (event: string) =>
			[...listening.values()].filter((name) => name === event).length,
		/** From now on subscriptions wait until `releaseListens`. */
		holdListens() {
			holding = true;
		},
		releaseListens() {
			holding = false;
			for (const release of heldListens.splice(0)) {
				release();
			}
		},
		restore() {
			for (const [name, descriptor] of saved) {
				if (descriptor) {
					Object.defineProperty(globalThis, name, descriptor);
				} else {
					delete (globalThis as Record<string, unknown>)[name];
				}
			}
		},
	};
}

/** Lets promise chains a test cannot reach settle. */
export async function flush(): Promise<void> {
	for (let tick = 0; tick < 20; tick++) {
		// biome-ignore lint/performance/noAwaitInLoops: each await lets one more step of a chain run
		await Promise.resolve();
	}
}
