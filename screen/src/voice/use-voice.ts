import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { ConversationId, Listening } from "@flawlezz/protocol";
import type { EngineClient, SendFailure } from "../engine/client.ts";
import { latestOnly, type LatestOnly } from "./sums.ts";
import { voiceShell, voiceProblem } from "./shell.ts";

/** What a spoken turn tells the engine of one conversation. */
export interface VoiceCommands {
	/** Everything heard so far in this turn. */
	readonly hear: (words: string) => Promise<void>;
	/** Ends the turn; `send` makes the words the learner's message. Resolves true when the engine took it. */
	readonly stopHearing: (send: boolean, words: string) => Promise<boolean>;
}

/**
 * Voice commands for one conversation, and what is heard in it. With the development stand in,
 * an engine that refuses `hear` still gets a believable turn: scripted sums shown locally, and
 * the words sent as an ordinary message.
 */
export function useVoiceCommands(
	client: EngineClient,
	conversationId: ConversationId,
	heard: Listening | undefined,
	report: (result: { ok: true } | { ok: false; error: SendFailure }) => boolean,
): VoiceCommands & { readonly listening?: Listening } {
	const [standIn, setStandIn] = useState<Listening>();
	const hear = useCallback(
		async (words: string) => {
			const result = await client.send({ type: "hear", conversationId, words });
			if (!result.ok && voiceShell?.standIn) {
				setStandIn(voiceShell.standIn.listening(words));
			}
		},
		[client, conversationId],
	);
	const stopHearing = useCallback(
		async (send: boolean, words: string) => {
			setStandIn(undefined);
			const result = await client.send({
				type: "stop-hearing",
				conversationId,
				send,
			});
			if (!result.ok && voiceShell?.standIn) {
				return send
					? report(
							await client.send({
								type: "say",
								conversationId,
								text: words.trim(),
							}),
						)
					: true;
			}
			return report(result);
		},
		[client, conversationId, report],
	);
	const listening = heard ?? standIn;
	return useMemo(
		() => ({ hear, stopHearing, ...(listening ? { listening } : {}) }),
		[hear, stopHearing, listening],
	);
}

export type VoicePhase = "idle" | "starting" | "listening" | "stopping";

export interface VoiceTurn {
	readonly phase: VoicePhase;
	/** The words heard so far, straight from the recognizer. */
	readonly words: string;
	/** Why the last turn failed, in words for the learner. */
	readonly problem?: string;
	readonly start: () => void;
	readonly finish: (send: boolean) => void;
}

/**
 * One spoken turn at a time: listens through the shell, passes what is heard to the engine,
 * and ends it by sending or dropping the words. Several panes may hold this at once; only the
 * one that started listening reacts to the shell's events.
 */
export function useVoiceTurn(commands: VoiceCommands): VoiceTurn {
	const [phase, setPhase] = useState<VoicePhase>("idle");
	const [words, setWords] = useState("");
	const [problem, setProblem] = useState<string>();
	// `finishing` once stop was asked; `closed` once the shell has stopped, which sends the last words first.
	const turn = useRef<{
		words: string;
		sender: LatestOnly<string>;
		finishing: boolean;
		closed: boolean;
	}>(undefined);
	const latest = useRef(commands);
	latest.current = commands;

	const finish = useCallback(
		async (send: boolean, failed?: string, shellStopped = false) => {
			const { current } = turn;
			if (!current || current.finishing) {
				return;
			}
			current.finishing = true;
			if (!send) {
				// Dropped words need nothing more from the shell, so the turn ends on screen at once; a
				// busy recognizer can take long to stop, and the words must not linger until it has.
				current.closed = true;
				setPhase("idle");
				setWords("");
				setProblem(failed);
				await current.sender.flush();
				await latest.current.stopHearing(false, current.words);
				if (!shellStopped) {
					await voiceShell?.stop().catch(() => undefined);
				}
				turn.current = undefined;
				return;
			}
			setPhase("stopping");
			if (!shellStopped) {
				await voiceShell?.stop().catch(() => undefined);
			}
			current.closed = true;
			await current.sender.flush();
			await latest.current.stopHearing(
				send && current.words.trim() !== "",
				current.words,
			);
			turn.current = undefined;
			setPhase("idle");
			setWords("");
			setProblem(failed);
		},
		[],
	);

	useEffect(
		() =>
			voiceShell?.listen((event) => {
				const { current } = turn;
				if (!current || current.closed) {
					return;
				}
				if (event.type === "heard") {
					current.words = event.text;
					setWords(event.text);
					current.sender.push(event.text);
				} else if (event.type === "stopped" && !current.finishing) {
					// The shell ended the turn itself: a failure drops the words, a natural end sends them.
					finish(!event.problem, event.problem, true);
				}
			}),
		[finish],
	);
	// Leaving the conversation mid turn drops it rather than leaving the microphone on.
	useEffect(
		() => () => {
			finish(false);
		},
		[finish],
	);

	const start = useCallback(async () => {
		if (!voiceShell || turn.current) {
			return;
		}
		setProblem(undefined);
		const started = {
			words: "",
			sender: latestOnly((text: string) => latest.current.hear(text)),
			finishing: false,
			closed: false,
		};
		turn.current = started;
		setPhase("starting");
		try {
			await voiceShell.start();
			setPhase((now) => (now === "starting" ? "listening" : now));
			// Tells the engine at once, before any words, so an open question card shows it listens;
			// unless the turn already ended while the shell was starting.
			if (turn.current === started) {
				started.sender.push("");
			}
		} catch (error) {
			turn.current = undefined;
			setPhase("idle");
			setProblem(voiceProblem(error));
		}
	}, []);

	return useMemo(
		() => ({
			phase,
			words,
			...(problem ? { problem } : {}),
			start: () => {
				start();
			},
			finish: (send: boolean) => {
				finish(send);
			},
		}),
		[phase, words, problem, start, finish],
	);
}
