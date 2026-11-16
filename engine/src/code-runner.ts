/**
 * Runs code for the Workspace through flawlezz-sandbox: each run is a throwaway Linux VM with
 * the language's container image, so nearly any language works without installing it.
 *
 * Whether runs can happen is asked once at start (`probe`); when they cannot, the runner says
 * why and everything that runs code stays hidden.
 */

import type { CodeLanguage } from "@flawlezz/protocol";

async function probe(binary: string): Promise<Availability> {
	const answer = await call(binary, ["probe"]);
	if ("error" in answer) {
		return { available: false, reason: answer.error };
	}
	return answer.value.available === true
		? { available: true }
		: {
				available: false,
				reason: String(
					answer.value.reason ?? "the sandbox cannot run code here",
				),
			};
}

async function runOnce(
	binary: string,
	store: string,
	request: RunRequest,
): Promise<RunResult> {
	const answer = await call(
		binary,
		["run", "--store", store],
		JSON.stringify(request),
	);
	if ("error" in answer) {
		return { ok: false, error: answer.error };
	}
	if (typeof answer.value.error === "string") {
		return { ok: false, error: answer.value.error };
	}
	return { ok: true, outcome: answer.value as unknown as RunOutcome };
}

/** Runs the sandbox once and reads its one JSON answer; a program that will not start or answers nonsense comes back as an error. */
async function call(
	binary: string,
	args: string[],
	stdin?: string,
): Promise<{ value: Record<string, unknown> } | { error: string }> {
	let text: string;
	try {
		const child = Bun.spawn([binary, ...args], {
			stdin: stdin === undefined ? "ignore" : new Blob([stdin]),
			stdout: "pipe",
			stderr: "pipe",
		});
		[text] = await Promise.all([
			new Response(child.stdout).text(),
			child.exited,
		]);
	} catch (error) {
		return {
			error: `the sandbox could not be started: ${(error as Error).message}`,
		};
	}
	try {
		const value: unknown = JSON.parse(text);
		if (typeof value === "object" && value !== null) {
			return { value: value as Record<string, unknown> };
		}
	} catch {
		// Falls through to the same answer as a non object.
	}
	return { error: "the sandbox gave an unreadable answer" };
}

/** What to run: an image (the language), the files, and the command. Limits are the sandbox's defaults unless given. */
export interface RunRequest {
	readonly image: string;
	readonly files: Readonly<Record<string, string>>;
	readonly command: readonly string[];
	readonly limits?: {
		readonly cpus?: number;
		readonly memoryMb?: number;
		readonly seconds?: number;
		readonly network?: boolean;
	};
}

/** What came out. `exit` is absent when the run was stopped at its time limit. */
export interface RunOutcome {
	readonly exit: number | null;
	readonly stdout: string;
	readonly stderr: string;
	readonly truncated: boolean;
	readonly timedOut: boolean;
	readonly millis: number;
}

export type RunResult =
	| { readonly ok: true; readonly outcome: RunOutcome }
	| { readonly ok: false; readonly error: string };

export type Availability =
	| { readonly available: true }
	| { readonly available: false; readonly reason: string };

export interface CodeRunner {
	readonly availability: Availability;
	/** Runs one request; runs wait for each other, so one VM is up at a time. Never throws. */
	run: (request: RunRequest) => Promise<RunResult>;
}

/** For a build or computer without a sandbox: never available. */
export const noCodeRunner: CodeRunner = {
	availability: { available: false, reason: "this build has no code runner" },
	run: async () => ({ ok: false, error: "this build has no code runner" }),
};

export interface CodeRunnerOptions {
	/** The flawlezz-sandbox program; undefined when this build ships none. */
	readonly binary: string | undefined;
	/** Where pulled images are kept. */
	readonly store: string;
}

export async function startCodeRunner({
	binary,
	store,
}: CodeRunnerOptions): Promise<CodeRunner> {
	if (!binary) {
		return noCodeRunner;
	}
	const availability = await probe(binary);
	let queue: Promise<unknown> = Promise.resolve();
	return {
		availability,
		run(request) {
			if (!availability.available) {
				return Promise.resolve({ ok: false, error: availability.reason });
			}
			const result = queue.then(() => runOnce(binary, store, request));
			queue = result;
			return result;
		},
	};
}

/** The language images the store keeps, with their unpacked size; empty when the sandbox cannot say. */
export async function storedImages(
	binary: string,
	store: string,
): Promise<CodeLanguage[]> {
	const answer = await call(binary, ["images", "--store", store]);
	if ("error" in answer || !Array.isArray(answer.value)) {
		return [];
	}
	return (answer.value as unknown[]).flatMap((entry) => {
		const { image, bytes } = (entry ?? {}) as Record<string, unknown>;
		return typeof image === "string" && typeof bytes === "number"
			? [{ image, bytes }]
			: [];
	});
}
