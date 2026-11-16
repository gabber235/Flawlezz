import {
	lastPadSend,
	type CodeRunPart,
	type Message,
	type MessageId,
	type Pad,
	type PadSentPart,
	type Part,
} from "@flawlezz/protocol";

export interface Run {
	readonly id: MessageId;
	readonly part: CodeRunPart;
}

export interface PadSend {
	readonly id: MessageId;
	readonly part: PadSentPart;
}

/**
 * What the learner did with the visual shown in message `shownIn`, oldest first: the parts after
 * it that `pick` takes as its own, given the visual's name. Showing it again starts over.
 */
function following<P extends Part>(
	messages: readonly Message[],
	shownIn: MessageId,
	pick: (part: Part, name: string) => part is P,
): { id: MessageId; part: P }[] {
	const start = messages.findIndex((m) => m.id === shownIn);
	const shown = messages[start]?.parts[0];
	if (start < 0 || shown?.kind !== "visual") {
		return [];
	}
	const found: { id: MessageId; part: P }[] = [];
	for (const message of messages.slice(start + 1)) {
		const part = message.parts[0];
		if (part?.kind === "visual" && part.name === shown.name) {
			break;
		}
		if (part && pick(part, shown.name)) {
			found.push({ id: message.id, part });
		}
	}
	return found;
}

/** Whether message `shownIn` shows the newest visual under its name: commands for that name reach the newest one. */
export function newestShowing(
	messages: readonly Message[],
	shownIn: MessageId,
): boolean {
	const shown = messages.find((m) => m.id === shownIn)?.parts[0];
	if (shown?.kind !== "visual") {
		return false;
	}
	return (
		messages.findLast(
			(m) => m.parts[0]?.kind === "visual" && m.parts[0].name === shown.name,
		)?.id === shownIn
	);
}

/** The runs of the workspace shown in message `shownIn`, oldest first. */
export function runsOf(
	messages: readonly Message[],
	shownIn: MessageId,
): Run[] {
	return following(
		messages,
		shownIn,
		(part, name): part is CodeRunPart =>
			part.kind === "code-run" && part.workspace === name,
	);
}

/** What the learner sent from the pad shown in message `shownIn`, oldest first. */
export function sendsOf(
	messages: readonly Message[],
	shownIn: MessageId,
): PadSend[] {
	return following(
		messages,
		shownIn,
		(part, name): part is PadSentPart =>
			part.kind === "pad-sent" && part.pad === name,
	);
}

/** The pad as the learner last sent it from this showing: every send is the whole pad. */
export const lastSent = (sends: readonly PadSend[]): PadSentPart | undefined =>
	sends.at(-1)?.part;

/** The lines a pad opens with: an unsent draft, then what was last sent, then the tutor's lines; always at least one line to write on. */
export function padLines(
	pad: Pad,
	sends: readonly PadSend[],
	draft: readonly string[] | undefined,
): readonly string[] {
	const lines = draft ?? lastSent(sends)?.lines ?? pad.lines;
	return lines.length > 0 ? lines : [""];
}

/** The send from the same pad before the one in message `index`, so its card can show only what changed. */
export function sentBefore(
	messages: readonly Message[],
	index: number,
): PadSentPart | undefined {
	const sent = messages[index]?.parts[0];
	return sent?.kind === "pad-sent"
		? lastPadSend(messages.slice(0, index), sent.pad)
		: undefined;
}

export type Tone = "pass" | "fail" | "ok" | "error";

/** How a run went, in words: a headline for the result panel and a short chip for the chat. */
export function outcome({ mode, result }: CodeRunPart): {
	readonly tone: Tone;
	readonly headline: string;
	readonly chip: string;
} {
	if (!result.ok) {
		return {
			tone: "error",
			headline: `Couldn't run it: ${result.error}`,
			chip: "Couldn't run",
		};
	}
	if (result.timedOut) {
		return {
			tone: "fail",
			headline: "Stopped: it ran past the time limit",
			chip: mode === "check" ? "Check: too long" : "Ran it: too long",
		};
	}
	if (mode === "check") {
		return result.exit === 0
			? { tone: "pass", headline: "Check passed", chip: "Check passed" }
			: {
					tone: "fail",
					headline: "Not yet: the check failed",
					chip: "Check: not yet",
				};
	}
	return result.exit === 0
		? {
				tone: "ok",
				headline: `Ran in ${Math.max(0.1, result.millis / 1000).toFixed(1)} s`,
				chip: "Ran it",
			}
		: {
				tone: "fail",
				headline: `Stopped with exit code ${result.exit}`,
				chip: `Ran it: exit ${result.exit}`,
			};
}
