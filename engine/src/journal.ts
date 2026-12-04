import { appendFile, mkdir, readdir, rm } from "node:fs/promises";
import { join } from "node:path";
import type {
	Command,
	CommandResult,
	ConversationEvent,
	ConversationId,
	Device,
	Message,
} from "@flawlezz/protocol";
import type { Context, TutorModel } from "./model.ts";

/** How many days of journal a folder keeps. */
const keptDays = 14;
const day = 24 * 60 * 60 * 1000;
/** A day's file: the engine's, or the shell's (`shell-` in front; shell/src/journal.rs). */
const fileName = /^(?:shell-)?(\d{4}-\d{2}-\d{2})\.jsonl(\.gz)?$/;

const dateOf = (time: number) => new Date(time).toISOString().slice(0, 10);

/** Gzips the days before `today` and deletes the days that are too old, the shell's files too. */
async function tidy(dir: string, today: string, time: number): Promise<void> {
	const oldest = dateOf(time - keptDays * day);
	for (const name of await readdir(dir)) {
		const [, date, gzipped] = name.match(fileName) ?? [];
		if (date === undefined) {
			continue;
		}
		const path = join(dir, name);
		if (date < oldest) {
			// biome-ignore lint/performance/noAwaitInLoops: one file at a time keeps a large backlog from opening every file at once.
			await rm(path, { force: true });
		} else if (date < today && gzipped === undefined) {
			// Added as another gzip member, never written over: the shell writes on its own clock,
			// so a line for a day already gzipped can land in a new plain file after the gzip.
			await appendFile(
				`${path}.gz`,
				Bun.gzipSync(await Bun.file(path).bytes()),
			);
			await rm(path, { force: true });
		}
	}
}

/** JSON drops an Error's message and stack; the journal keeps them. */
function errorsAsText(_key: string, value: unknown): unknown {
	return value instanceof Error
		? { error: value.message, stack: value.stack }
		: value;
}

/** The text of the last message a model was given. */
function lastAsked(context: Context): string {
	const last = context.messages.at(-1);
	if (!last) {
		return "";
	}
	if (typeof last.content === "string") {
		return last.content;
	}
	return last.content
		.map((part) => (part.type === "text" ? part.text : `[${part.type}]`))
		.join("\n");
}

/**
 * A record of what the engine did, kept so a problem can be looked at afterwards: every command
 * and what came of it, every change to a conversation, every model call with its reply or error,
 * and every problem. It records everything rather than chosen lines, so it also covers problems
 * nobody thought of. It stays on this computer.
 */
export interface Journal {
	/** Adds one entry, stamped with the time. Never throws and never waits: writing happens behind it. */
	readonly record: (entry: JournalEntry) => void;
	/** Resolves once every entry recorded so far is written. */
	readonly flushed: () => Promise<void>;
}

export type JournalEntry =
	| ({
			/** Recorded when the command ends; it started `ms` before `t`. */
			readonly kind: "command";
			readonly device: Device;
			readonly command: Command;
			readonly ms: number;
	  } & ({ readonly result: CommandResult } | { readonly error: unknown }))
	| {
			readonly kind: "event";
			readonly conversation: ConversationId;
			readonly event: ConversationEvent;
			/** For a completed message, the whole message, since its streamed text is not recorded. */
			readonly message?: Message;
	  }
	| {
			readonly kind: "model-call";
			readonly model: string;
			readonly tools: readonly string[];
			/** The last message the model was given: for a background job its whole prompt. */
			readonly asked: string;
			readonly ms: number;
			readonly outcome: ModelOutcome;
	  }
	| {
			/** A decision the engine made by itself that a learner can only see as nothing happening. */
			readonly kind: "decision";
			readonly conversation: ConversationId;
			readonly what: string;
			readonly details?: Readonly<Record<string, unknown>>;
	  }
	| { readonly kind: "problem"; readonly message: string };

export type ModelOutcome =
	| {
			readonly ended: "reply";
			readonly content: unknown;
			readonly usage: unknown;
	  }
	| { readonly ended: "error"; readonly error: string }
	/** The caller stopped reading: a newer call replaced it, or it took too long. */
	| { readonly ended: "stopped" };

/** A journal that keeps nothing, for tests and for an engine started without a data folder. */
export const noJournal: Journal = {
	record: () => undefined,
	flushed: () => Promise.resolve(),
};

/**
 * A journal in `dir`, one JSON line per entry, one file per day (UTC): `2026-12-04.jsonl`. Days
 * before today are gzipped (`.jsonl.gz`, read with `zcat | jq`) and days older than two weeks
 * are deleted, when the journal opens and when a new day starts.
 */
export async function folderJournal(
	dir: string,
	now: () => number = Date.now,
): Promise<Journal> {
	await mkdir(dir, { recursive: true });
	let today = dateOf(now());
	// One write at a time, in order; a failed write is reported and the next one still goes.
	let writing = Promise.resolve();
	const after = (step: () => Promise<void>) => {
		writing = writing.then(step).catch((error: unknown) => {
			// The journal cannot journal its own failure; stderr is the engine's other log channel.
			// biome-ignore lint/suspicious/noConsole: the journal's own failure goes to stderr, see log.ts.
			console.error("could not write the journal:", error);
		});
	};
	const opened = now();
	after(() => tidy(dir, today, opened));

	return {
		record(entry) {
			const time = now();
			const date = dateOf(time);
			if (date !== today) {
				today = date;
				after(() => tidy(dir, date, time));
			}
			const t = new Date(time).toISOString();
			let line: string;
			try {
				line = JSON.stringify({ t, ...entry }, errorsAsText);
			} catch (error) {
				// A value JSON cannot hold (a cycle, a bigint) still leaves a trace of the entry.
				line = JSON.stringify({
					t,
					kind: entry.kind,
					unwritable: String(error),
				});
			}
			after(() => appendFile(join(dir, `${date}.jsonl`), `${line}\n`));
		},
		flushed: () => writing,
	};
}

/**
 * `model`, recording each call in `journal` once it ends: what it was asked, how long it took,
 * and its reply, its error or that the caller stopped reading.
 */
export function journaledModel(
	model: TutorModel,
	name: string,
	journal: Journal,
): TutorModel {
	if (journal === noJournal) {
		return model;
	}
	return (context, signal) =>
		(async function* () {
			const started = performance.now();
			let outcome: ModelOutcome = { ended: "stopped" };
			try {
				for await (const event of model(context, signal)) {
					if (event.type === "done") {
						outcome = {
							ended: "reply",
							content: event.message.content,
							usage: event.message.usage,
						};
					} else if (event.type === "error") {
						outcome = {
							ended: "error",
							error: event.error.errorMessage ?? event.reason,
						};
					}
					yield event;
				}
			} finally {
				journal.record({
					kind: "model-call",
					model: name,
					tools: context.tools?.map((tool) => tool.name) ?? [],
					asked: lastAsked(context),
					ms: Math.round(performance.now() - started),
					outcome,
				});
			}
		})();
}
