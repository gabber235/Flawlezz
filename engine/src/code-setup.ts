/**
 * Running code, as the learner turns it on in settings: the runner (the sandbox program, its
 * guest, and the libkrun libraries) is downloaded on demand, each file checked against the
 * checksum this build was made with, and installed in one rename so a stopped or failed
 * download never leaves a runner that half works.
 *
 * ```text
 * <dataDir>/runner/           the installed runner and installed.json, naming the files it holds
 * <dataDir>/.runner-download/ a download in progress, renamed to runner/ once every file checks out
 * <dataDir>/sandbox/          the sandbox's store: language images, kept when the runner is removed
 * <dataDir>/code-off          present while a sandbox built on this computer is turned off
 * ```
 *
 * A downloaded runner is off when it is not installed, so turning it off removes it. A sandbox
 * built here has nothing to remove; turning it off is remembered by the marker instead.
 */

import {
	chmod,
	mkdir,
	readFile,
	rename,
	rm,
	stat,
	writeFile,
} from "node:fs/promises";
import { join } from "node:path";
import process from "node:process";
import type {
	CodeLanguage,
	CodeSetup,
	Command,
	CommandResult,
} from "@flawlezz/protocol";
import {
	type Availability,
	type CodeRunner,
	startCodeRunner,
	storedImages,
} from "./code-runner.ts";
import { refuse } from "./refusal.ts";

const program = "flawlezz-sandbox";
const marker = "installed.json";

/** A download that failed in a way the learner should read. */
class DownloadProblem extends Error {}

type State =
	| { readonly status: "unavailable"; readonly reason: string }
	| { readonly status: "off"; readonly problem?: string }
	| {
			readonly status: "downloading";
			readonly done: number;
			readonly stop: AbortController;
			readonly finished: Promise<void>;
	  }
	| {
			readonly status: "ready";
			readonly inner: CodeRunner;
			readonly binary: string;
			readonly languages: readonly CodeLanguage[];
	  };

export type CodeCommand = Extract<
	Command,
	{ type: "turn-on-code" | "turn-off-code" | "clear-code-languages" }
>;
export type CodeSetupListener = (setup: CodeSetup) => void;

/** One file of the runner, as the build recorded it. */
export interface RunnerEntry {
	readonly name: string;
	/** Lowercase hex. */
	readonly sha256: string;
	readonly bytes: number;
	readonly executable?: boolean;
}

export interface RunnerFile extends RunnerEntry {
	/** Empty while no release is published. */
	readonly url: string;
}

export interface CodeService {
	readonly setup: CodeSetup;
	/** Calls `listener` with the current setup, then after every change. Returns the unsubscribe function. */
	subscribe: (listener: CodeSetupListener) => () => void;
	execute: (command: CodeCommand) => Promise<CommandResult>;
	/** Follows the setup: available only while ready. */
	readonly runner: CodeRunner;
}

export interface CodeSetupOptions {
	readonly dataDir: string;
	readonly files: readonly RunnerFile[];
	readonly fetch?: typeof fetch;
	/** Why this computer cannot run VMs, or undefined when it can. */
	readonly platform?: () => string | undefined;
	/** A sandbox built on this computer (the devenv's); used as is, with nothing to download. */
	readonly builtHere?: string | undefined;
	/** The least time between two progress updates. */
	readonly progressMillis?: number;
}

/**
 * The runner files at `base`, the folder URL a release keeps them in. An empty base, a build
 * that names no release, keeps the download refused in words.
 */
export function runnerFiles(
	entries: readonly RunnerEntry[],
	base: string,
): RunnerFile[] {
	return entries.map((entry) => ({
		...entry,
		url: base ? `${base}${entry.name}` : "",
	}));
}

/** For a build without a runner. */
export const noCode: CodeService = {
	setup: { status: "unavailable", reason: "this build has no code runner" },
	subscribe(listener) {
		listener(this.setup);
		return () => {
			// Nothing to stop: this setup never changes.
		};
	},
	execute: async () => ({
		ok: false,
		error: { code: "no-code-runner", message: "this build has no code runner" },
	}),
	runner: {
		availability: { available: false, reason: "this build has no code runner" },
		run: async () => ({ ok: false, error: "this build has no code runner" }),
	},
};

/** Whether this computer can run the sandbox's VMs, in the words the settings page shows. */
export function hostPlatform(): string | undefined {
	if (process.platform === "darwin") {
		if (process.arch !== "arm64") {
			return "running code needs a Mac with Apple silicon";
		}
		const support = Bun.spawnSync(["/usr/sbin/sysctl", "-n", "kern.hv_support"])
			.stdout.toString()
			.trim();
		return support === "1"
			? undefined
			: "this Mac does not allow virtual machines";
	}
	if (process.platform === "linux") {
		const kvm = Bun.spawnSync([
			"test",
			"-r",
			"/dev/kvm",
			"-a",
			"-w",
			"/dev/kvm",
		]);
		return kvm.exitCode === 0
			? undefined
			: "running code needs KVM: /dev/kvm is missing or this user may not use it";
	}
	return "running code on this system comes later";
}

export async function startCodeSetup({
	dataDir,
	files,
	fetch: fetcher = fetch,
	platform = hostPlatform,
	builtHere,
	progressMillis = 100,
}: CodeSetupOptions): Promise<CodeService> {
	const installed = join(dataDir, "runner");
	const partial = join(dataDir, ".runner-download");
	const store = join(dataDir, "sandbox");
	const offMarker = join(dataDir, "code-off");
	const total = files.reduce((sum, file) => sum + file.bytes, 0);
	const listeners = new Set<CodeSetupListener>();
	// Runs and clearing the store wait for each other, so a clear never pulls an image out from under a run.
	let queue: Promise<unknown> = Promise.resolve();

	const view = (): CodeSetup => {
		switch (state.status) {
			case "unavailable":
				return { status: "unavailable", reason: state.reason };
			case "off":
				return {
					status: "off",
					downloadBytes: builtHere ? 0 : total,
					...(state.problem ? { problem: state.problem } : {}),
				};
			case "downloading":
				return { status: "downloading", done: state.done, total };
			case "ready":
				return {
					status: "ready",
					languages: state.languages,
					...(builtHere ? { builtHere: true as const } : {}),
				};
		}
	};
	const publish = () => {
		const setup = view();
		for (const listener of listeners) {
			listener(setup);
		}
	};

	/** Probes a sandbox program and becomes ready with it, or says why it cannot run code. */
	async function readyWith(
		binary: string,
	): Promise<
		| Extract<State, { status: "ready" }>
		| { readonly status: "off"; readonly problem: string }
	> {
		const inner = await startCodeRunner({ binary, store });
		if (!inner.availability.available) {
			return {
				status: "off",
				problem: `the code runner cannot run here: ${inner.availability.reason}`,
			};
		}
		return {
			status: "ready",
			inner,
			binary,
			languages: await storedImages(binary, store),
		};
	}

	/** A sandbox built here that cannot run is a fact about this computer, not something to download. */
	async function readyBuiltHere(binary: string): Promise<State> {
		const probed = await readyWith(binary);
		return probed.status === "off"
			? { status: "unavailable", reason: probed.problem }
			: probed;
	}

	async function installedMatches(): Promise<boolean> {
		try {
			const recorded = JSON.parse(
				await readFile(join(installed, marker), "utf8"),
			) as { files?: { name: string; sha256: string }[] };
			const same =
				recorded.files?.length === files.length &&
				files.every(
					(file, i) =>
						recorded.files?.[i]?.name === file.name &&
						recorded.files[i]?.sha256 === file.sha256,
				);
			return (
				same &&
				(
					await Promise.all(
						files.map((file) =>
							stat(join(installed, file.name)).then(
								(s) => s.size === file.bytes,
								() => false,
							),
						),
					)
				).every(Boolean)
			);
		} catch {
			return false;
		}
	}

	/** Fetches one runner file into the partial folder, checked against its checksum. */
	async function fetchFile(
		file: RunnerFile,
		stop: AbortController,
		counted: (bytes: number) => void,
	): Promise<void> {
		const response = await fetcher(file.url, { signal: stop.signal });
		if (!(response.ok && response.body)) {
			throw new DownloadProblem(
				`the download of ${file.name} answered ${response.status}`,
			);
		}
		const hasher = new Bun.CryptoHasher("sha256");
		const sink = Bun.file(join(partial, file.name)).writer();
		for await (const chunk of response.body) {
			hasher.update(chunk);
			sink.write(chunk);
			counted(chunk.length);
		}
		await sink.end();
		if (hasher.digest("hex") !== file.sha256) {
			throw new DownloadProblem(
				`${file.name} did not match its checksum, so nothing was installed`,
			);
		}
		if (file.executable) {
			await chmod(join(partial, file.name), 0o755);
		}
	}

	/** Records what the partial folder holds and swaps it in as the installed runner. */
	async function installPartial(): Promise<void> {
		await writeFile(
			join(partial, marker),
			JSON.stringify({
				files: files.map(({ name, sha256 }) => ({ name, sha256 })),
			}),
		);
		await rm(installed, { recursive: true, force: true });
		await rename(partial, installed);
	}

	/** Makes the installed runner the state, or removes it when it cannot run or the learner turned it off. */
	async function settleInstall(stop: AbortController): Promise<void> {
		const next = stop.signal.aborted
			? undefined
			: await readyWith(join(installed, program));
		// Turned off while the last step ran: what was installed goes too.
		if (!next || stop.signal.aborted) {
			await rm(installed, { recursive: true, force: true });
			return;
		}
		state = next;
		if (state.status !== "ready") {
			await rm(installed, { recursive: true, force: true });
		}
		publish();
	}

	async function download(stop: AbortController): Promise<void> {
		let done = 0;
		let shown = 0;
		const progress = (force: boolean) => {
			if (state.status !== "downloading" || state.stop !== stop) {
				return;
			}
			if (!force && Date.now() - shown < progressMillis) {
				return;
			}
			shown = Date.now();
			state = { ...state, done };
			publish();
		};
		try {
			await rm(partial, { recursive: true, force: true });
			await mkdir(partial, { recursive: true });
			for (const file of files) {
				// biome-ignore lint/performance/noAwaitInLoops: one file at a time by design: the bandwidth goes to one file, and a stop ends the download at the file it is on.
				await fetchFile(file, stop, (bytes) => {
					done += bytes;
					progress(false);
				});
			}
			progress(true);
			await installPartial();
		} catch (error) {
			await rm(partial, { recursive: true, force: true });
			if (stop.signal.aborted) {
				return;
			}
			state = {
				status: "off",
				problem:
					error instanceof DownloadProblem
						? error.message
						: `the download failed: ${(error as Error).message}`,
			};
			publish();
			return;
		}
		await settleInstall(stop);
	}

	async function refreshLanguages(): Promise<void> {
		if (state.status !== "ready") {
			return;
		}
		const current = state;
		const languages = await storedImages(current.binary, store);
		if (
			state !== current ||
			JSON.stringify(languages) === JSON.stringify(current.languages)
		) {
			return;
		}
		state = { ...current, languages };
		publish();
	}

	const unavailableReason = platform();
	async function initialState(): Promise<State> {
		if (unavailableReason) {
			return { status: "unavailable", reason: unavailableReason };
		}
		if (builtHere) {
			return (await Bun.file(offMarker).exists())
				? { status: "off" }
				: readyBuiltHere(builtHere);
		}
		return (await installedMatches())
			? readyWith(join(installed, program))
			: { status: "off" };
	}
	let state: State = await initialState();
	// A download the engine quit in the middle of is never resumed.
	if (!builtHere) {
		await rm(partial, { recursive: true, force: true });
	}

	const availability = (): Availability => {
		switch (state.status) {
			case "unavailable":
				return { available: false, reason: state.reason };
			case "ready":
				return state.inner.availability;
			default:
				return {
					available: false,
					reason: "running code is turned off in settings",
				};
		}
	};

	const noRunner = (message: string) => refuse("no-code-runner", message);

	async function turnOn(): Promise<CommandResult> {
		if (state.status === "unavailable") {
			return noRunner(state.reason);
		}
		if (state.status !== "off") {
			return { ok: true };
		}
		if (builtHere) {
			await rm(offMarker, { force: true });
			state = await readyBuiltHere(builtHere);
			publish();
			return state.status === "unavailable"
				? noRunner(state.reason)
				: { ok: true };
		}
		if (files.length === 0 || files.some((file) => !file.url)) {
			const problem = "the download is not published yet";
			state = { status: "off", problem };
			publish();
			return noRunner(problem);
		}
		const stop = new AbortController();
		// The download only reads the state after its first await, so the state is in place by then.
		state = {
			status: "downloading",
			done: 0,
			stop,
			finished: download(stop),
		};
		publish();
		return { ok: true };
	}

	async function turnOff(): Promise<CommandResult> {
		if (state.status === "unavailable") {
			return noRunner(state.reason);
		}
		if (builtHere) {
			await mkdir(dataDir, { recursive: true });
			await writeFile(offMarker, "");
			state = { status: "off" };
		} else if (state.status === "downloading") {
			const { stop, finished } = state;
			stop.abort();
			state = { status: "off" };
			await finished;
		} else {
			state = { status: "off" };
			await rm(installed, { recursive: true, force: true });
		}
		publish();
		return { ok: true };
	}

	async function clearLanguages(): Promise<CommandResult> {
		const cleared = queue.then(() =>
			Promise.all([
				rm(join(store, "images"), { recursive: true, force: true }),
				rm(join(store, "refs"), { recursive: true, force: true }),
			]),
		);
		queue = cleared.catch(() => {
			// The failure reaches the caller below; the queue only waits for the clearing to end.
		});
		await cleared;
		if (state.status === "ready") {
			state = { ...state, languages: [] };
		}
		publish();
		return { ok: true };
	}

	function execute(command: CodeCommand): Promise<CommandResult> {
		switch (command.type) {
			case "turn-on-code":
				return turnOn();
			case "turn-off-code":
				return turnOff();
			case "clear-code-languages":
				return clearLanguages();
		}
	}

	return {
		get setup() {
			return view();
		},
		subscribe(listener) {
			listeners.add(listener);
			listener(view());
			return () => listeners.delete(listener);
		},
		runner: {
			get availability() {
				return availability();
			},
			run(request) {
				if (state.status !== "ready") {
					return Promise.resolve({
						ok: false,
						error: (availability() as { reason: string }).reason,
					});
				}
				const { inner } = state;
				const result = queue.then(() => inner.run(request));
				queue = result.then(refreshLanguages);
				return result;
			},
		},
		execute,
	};
}
