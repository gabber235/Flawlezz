import { inspect } from "node:util";
import type { Journal } from "./journal.ts";

/**
 * Where problems are also recorded, once the engine opened its journal. Problems come from
 * every module, like stderr, so this is one channel for the whole process too.
 */
let problemJournal: Journal | undefined;

/** Records every later problem in `journal` as well as on stderr. */
export function journalProblems(journal: Journal): void {
	problemJournal = journal;
}

/**
 * The engine's log of problems. It goes to stderr, which the Mac shell reads, and to the journal;
 * stdout is kept for the events the shell acts on, such as `ready`.
 */
export function logProblem(...parts: readonly unknown[]): void {
	// biome-ignore lint/suspicious/noConsole: stderr is the engine's log channel; the Mac shell reads it.
	console.error(...parts);
	problemJournal?.record({
		kind: "problem",
		message: parts
			.map((part) => (typeof part === "string" ? part : inspect(part)))
			.join(" "),
	});
}
