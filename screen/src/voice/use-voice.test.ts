import { afterEach, describe, expect, test } from "bun:test";
import { conversationId, type Listening } from "@flawlezz/protocol";
import { act } from "react";
import type { EngineClient } from "../engine/client.ts";
import { cleanup, renderHook, settle } from "../testing/render-hook.tsx";
import type { VoiceEvent, VoiceShell } from "./shell.ts";
import {
	useVoiceCommands,
	useVoiceTurn,
	type VoiceCommands,
} from "./use-voice.ts";

afterEach(cleanup);

/** A promise the test resolves or rejects when it chooses. */
function later<T = void>() {
	let resolve!: (value: T) => void;
	let reject!: (error: unknown) => void;
	const promise = new Promise<T>((yes, no) => {
		resolve = yes;
		reject = no;
	});
	return { promise, resolve, reject };
}

/** A voice shell whose start and stop wait for the test, and whose events the test emits. */
function fakeShell() {
	const listeners = new Set<(event: VoiceEvent) => void>();
	// Each start waits on its own promise, oldest first, so a slow start can end after a newer one began.
	const starts: ReturnType<typeof later<void>>[] = [];
	let stopping = later();
	const log: string[] = [];
	const shell: VoiceShell = {
		recognizers: async () => [],
		choose: async () => undefined,
		download: async () => undefined,
		start: () => {
			log.push("shell start");
			const start = later<void>();
			starts.push(start);
			return start.promise;
		},
		stop: () => {
			log.push("shell stop");
			return stopping.promise;
		},
		listen: (onEvent) => {
			listeners.add(onEvent);
			return () => listeners.delete(onEvent);
		},
	};
	return {
		shell,
		log,
		listeners,
		emit: (event: VoiceEvent) => {
			for (const listener of listeners) {
				listener(event);
			}
		},
		started: async () => {
			starts.shift()?.resolve();
			await settle();
		},
		failToStart: async (error: unknown) => {
			starts.shift()?.reject(error);
			await settle();
		},
		stopped: async () => {
			// The stop may only be asked once what came before it has settled.
			await settle();
			stopping.resolve();
			stopping = later();
			await settle();
		},
	};
}

/** Commands that answer at once and write down what reached the engine, in order. */
function fakeCommands(log: string[]): VoiceCommands {
	return {
		hear: (words) => {
			log.push(`hear "${words}"`);
			return Promise.resolve();
		},
		stopHearing: (send, words) => {
			log.push(`stop-hearing ${send ? "send" : "drop"} "${words}"`);
			return Promise.resolve(true);
		},
	};
}

async function voiceTurn() {
	const fake = fakeShell();
	const commands = fakeCommands(fake.log);
	const hook = await renderHook(() => useVoiceTurn(commands, fake.shell));
	return { ...fake, hook, turn: hook.result };
}

describe("useVoiceTurn", () => {
	test("a turn starts, tells the engine it listens, passes words on and sends them", async () => {
		const { turn, log, emit, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await settle();
		expect(turn().phase).toBe("starting");
		await started();
		expect(turn().phase).toBe("listening");
		await act(() => emit({ type: "heard", text: "two plus" }));
		await act(() => emit({ type: "heard", text: "two plus two" }));
		await settle();
		expect(turn().words).toBe("two plus two");
		await act(() => turn().finish(true));
		await settle();
		expect(turn().phase).toBe("stopping");
		await stopped();
		expect(turn().phase).toBe("idle");
		expect(turn().words).toBe("");
		expect(log).toEqual([
			"shell start",
			'hear ""',
			'hear "two plus"',
			'hear "two plus two"',
			"shell stop",
			'stop-hearing send "two plus two"',
		]);
	});

	test("pressing start again while a turn runs starts nothing more", async () => {
		const { turn, log, started } = await voiceTurn();
		await act(() => turn().start());
		await act(() => turn().start());
		await settle();
		await act(() => turn().start());
		await started();
		await act(() => turn().start());
		await settle();
		expect(log.filter((line) => line === "shell start")).toHaveLength(1);
	});

	test("finishing twice ends the turn once", async () => {
		const { turn, log, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await started();
		await act(() => turn().finish(true));
		await act(() => turn().finish(true));
		await act(() => turn().finish(false));
		await stopped();
		expect(log.filter((line) => line.startsWith("stop-hearing"))).toEqual([
			'stop-hearing drop ""',
		]);
		expect(log.filter((line) => line === "shell stop")).toHaveLength(1);
	});

	test("sending a turn with no words drops it", async () => {
		const { turn, log, emit, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await started();
		await act(() => emit({ type: "heard", text: "   " }));
		await act(() => turn().finish(true));
		await stopped();
		expect(log.at(-1)).toBe('stop-hearing drop "   "');
	});

	test("dropping clears the screen at once, before the shell has stopped", async () => {
		const { turn, log, emit, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await started();
		await act(() => emit({ type: "heard", text: "never mind" }));
		await act(() => turn().finish(false));
		await settle();
		expect(turn().phase).toBe("idle");
		expect(turn().words).toBe("");
		// Words the shell still reports while it stops belong to no turn.
		await act(() => emit({ type: "heard", text: "never mind that" }));
		await stopped();
		expect(turn().words).toBe("");
		expect(log).not.toContain('hear "never mind that"');
		expect(log).toContain('stop-hearing drop "never mind"');
	});

	test("a shell that stops by itself sends the words, or drops them with its problem", async () => {
		const { turn, log, emit, started } = await voiceTurn();
		await act(() => turn().start());
		await started();
		await act(() => emit({ type: "heard", text: "four" }));
		await act(() => emit({ type: "stopped" }));
		await settle();
		expect(turn().phase).toBe("idle");
		expect(log.at(-1)).toBe('stop-hearing send "four"');
		expect(log).not.toContain("shell stop");

		await act(() => turn().start());
		await started();
		await act(() => emit({ type: "heard", text: "five" }));
		await act(() =>
			emit({ type: "stopped", problem: "The microphone went away." }),
		);
		await settle();
		expect(turn().problem).toBe("The microphone went away.");
		expect(log.at(-1)).toBe('stop-hearing drop "five"');
	});

	test("a shell that cannot start shows why, and the next turn can start", async () => {
		const { turn, log, failToStart, started } = await voiceTurn();
		await act(() => turn().start());
		await failToStart("Microphone access was denied.");
		expect(turn().phase).toBe("idle");
		expect(turn().problem).toBe("Microphone access was denied.");
		expect(log).not.toContain('hear ""');

		await act(() => turn().start());
		await settle();
		expect(turn().problem).toBeUndefined();
		await started();
		expect(turn().phase).toBe("listening");
	});

	test("a turn dropped while the shell starts never tells the engine it listens", async () => {
		const { turn, log, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await settle();
		await act(() => turn().finish(false));
		await settle();
		await started();
		await stopped();
		expect(turn().phase).toBe("idle");
		expect(log).not.toContain('hear ""');
	});

	test("a turn sent while the shell starts never tells the engine it listens", async () => {
		const { turn, log, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await settle();
		await act(() => turn().finish(true));
		await settle();
		await started();
		await stopped();
		expect(turn().phase).toBe("idle");
		expect(log).not.toContain('hear ""');
		expect(log.at(-1)).toBe('stop-hearing drop ""');
	});

	test("a start that fails after its turn was dropped leaves the next turn alone", async () => {
		const { turn, log, failToStart, started, stopped } = await voiceTurn();
		await act(() => turn().start());
		await settle();
		await act(() => turn().finish(false));
		await stopped();
		await act(() => turn().start());
		await settle();
		expect(turn().phase).toBe("starting");
		await failToStart("Voice stopped working.");
		expect(turn().phase).toBe("starting");
		expect(turn().problem).toBeUndefined();
		await started();
		expect(turn().phase).toBe("listening");
		expect(log.at(-1)).toBe('hear ""');
	});

	test("leaving mid turn drops it and lets go of the microphone", async () => {
		const { hook, log, emit, listeners, started, stopped } = await voiceTurn();
		await act(() => hook.result().start());
		await started();
		await act(() => emit({ type: "heard", text: "half a" }));
		await settle();
		await hook.unmount();
		await stopped();
		expect(listeners.size).toBe(0);
		expect(log.slice(-2)).toEqual(['stop-hearing drop "half a"', "shell stop"]);
	});

	test("leaving while the shell starts drops the turn and stops the shell", async () => {
		const { hook, log, started, stopped } = await voiceTurn();
		await act(() => hook.result().start());
		await settle();
		await hook.unmount();
		await started();
		await stopped();
		expect(log).toEqual(["shell start", 'stop-hearing drop ""', "shell stop"]);
	});

	test("without a shell nothing starts", async () => {
		const commands = fakeCommands([]);
		const hook = await renderHook(() => useVoiceTurn(commands, undefined));
		await act(() => hook.result().start());
		await settle();
		expect(hook.result().phase).toBe("idle");
	});

	test("a pane that did not start the turn ignores the shell's events", async () => {
		const fake = fakeShell();
		const mine = await renderHook(() =>
			useVoiceTurn(fakeCommands(fake.log), fake.shell),
		);
		const other = await renderHook(() =>
			useVoiceTurn(fakeCommands([]), fake.shell),
		);
		await act(() => mine.result().start());
		await fake.started();
		await act(() => fake.emit({ type: "heard", text: "mine" }));
		await settle();
		expect(mine.result().words).toBe("mine");
		expect(other.result().words).toBe("");
		expect(other.result().phase).toBe("idle");
	});
});

describe("useVoiceCommands", () => {
	const main = conversationId("main");
	const heard: Listening = { words: "from the engine", sums: [] };
	const standInListening: Listening = { words: "stand in", sums: [] };

	function engine(answers: Record<string, boolean>) {
		const sent: { type: string }[] = [];
		const client = {
			send: (command: { type: string }) => {
				sent.push(command);
				return Promise.resolve(
					answers[command.type] === false
						? {
								ok: false as const,
								error: { code: "unreachable" as const, message: "no" },
							}
						: { ok: true as const },
				);
			},
		} as unknown as EngineClient;
		return { client, sent };
	}

	test("passes words and the end of the turn to the engine, and reports the result", async () => {
		const { client, sent } = engine({});
		const reports: unknown[] = [];
		const hook = await renderHook(() =>
			useVoiceCommands(client, main, heard, (result) => {
				reports.push(result);
				return result.ok;
			}),
		);
		await act(() => hook.result().hear("two"));
		expect(await act(() => hook.result().stopHearing(true, "two"))).toBe(true);
		expect(sent).toEqual([
			{ type: "hear", conversationId: main, words: "two" },
			{ type: "stop-hearing", conversationId: main, send: true },
		] as never);
		expect(reports).toEqual([{ ok: true }]);
		expect(hook.result().listening).toBe(heard);
	});

	test("an engine that refuses voice, with the stand in, shows its scripted turn and sends the words as a message", async () => {
		const { client, sent } = engine({ hear: false, "stop-hearing": false });
		const shell = {
			...fakeShell().shell,
			standIn: { listening: () => standInListening },
		};
		const hook = await renderHook(() =>
			useVoiceCommands(client, main, undefined, (result) => result.ok, shell),
		);
		await act(() => hook.result().hear("so for the"));
		await settle();
		expect(hook.result().listening).toBe(standInListening);
		expect(
			await act(() => hook.result().stopHearing(true, "  so for the boxes  ")),
		).toBe(true);
		await settle();
		expect(hook.result().listening).toBeUndefined();
		expect(sent.at(-1)).toEqual({
			type: "say",
			conversationId: main,
			text: "so for the boxes",
		} as never);
	});

	test("without the stand in a refused stop is reported as it is", async () => {
		const { client, sent } = engine({ "stop-hearing": false });
		const hook = await renderHook(() =>
			useVoiceCommands(client, main, undefined, (result) => result.ok),
		);
		expect(await act(() => hook.result().stopHearing(true, "x"))).toBe(false);
		expect(sent.map((command) => command.type)).toEqual(["stop-hearing"]);
	});
});
