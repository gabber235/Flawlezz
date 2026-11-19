import Type from "typebox";
import { Compile } from "typebox/compile";
import { type Drawing, inkLimits } from "./conversation.ts";
import type {
	ConversationId,
	FactId,
	LessonId,
	MaterialId,
	TeachingId,
} from "./ids.ts";
import {
	type ModelRole,
	type SearchEngineId,
	type SignInMethod,
	searchEngineIds,
} from "./setup.ts";

const strict = { additionalProperties: false } as const;
const ConversationIdField = Type.String({ minLength: 1 });
const MaterialIdField = Type.String({ minLength: 1, maxLength: 100 });
const LessonIdField = Type.String({ minLength: 1, maxLength: 100 });
const SearchEngineField = Type.Union(
	searchEngineIds.map((id) => Type.Literal(id)),
);

/** One schema per command type, so a bad command is explained against the command it meant to be. */
const schemas = {
	say: Type.Object(
		{
			type: Type.Literal("say"),
			conversationId: ConversationIdField,
			text: Type.String({ pattern: "\\S" }),
		},
		strict,
	),
	stop: Type.Object(
		{ type: Type.Literal("stop"), conversationId: ConversationIdField },
		strict,
	),
	"sign-in": Type.Object(
		{
			type: Type.Literal("sign-in"),
			provider: Type.String({ minLength: 1, maxLength: 100 }),
			method: Type.Union([Type.Literal("account"), Type.Literal("key")]),
		},
		strict,
	),
	// Blank is a real answer: "leave blank for github.com".
	"answer-sign-in": Type.Object(
		{
			type: Type.Literal("answer-sign-in"),
			text: Type.String({ maxLength: 4096 }),
		},
		strict,
	),
	"cancel-sign-in": Type.Object(
		{ type: Type.Literal("cancel-sign-in") },
		strict,
	),
	disconnect: Type.Object(
		{
			type: Type.Literal("disconnect"),
			provider: Type.String({ minLength: 1, maxLength: 100 }),
		},
		strict,
	),
	"choose-model": Type.Object(
		{
			type: Type.Literal("choose-model"),
			provider: Type.String({ minLength: 1, maxLength: 100 }),
			model: Type.String({ minLength: 1, maxLength: 300 }),
			role: Type.Optional(
				Type.Union([Type.Literal("tutor"), Type.Literal("background")]),
			),
		},
		strict,
	),
	answer: Type.Object(
		{
			type: Type.Literal("answer"),
			conversationId: ConversationIdField,
			ask: Type.String({ minLength: 1, maxLength: 100 }),
			text: Type.String({ maxLength: 4000 }),
			dontKnow: Type.Optional(Type.Boolean()),
		},
		strict,
	),
	"retry-reading": Type.Object(
		{ type: Type.Literal("retry-reading"), material: MaterialIdField },
		strict,
	),
	"remove-material": Type.Object(
		{ type: Type.Literal("remove-material"), material: MaterialIdField },
		strict,
	),
	"report-visual": Type.Object(
		{
			type: Type.Literal("report-visual"),
			conversationId: ConversationIdField,
			name: Type.String({ minLength: 1, maxLength: 40 }),
			problem: Type.String({ minLength: 1, maxLength: 500 }),
		},
		strict,
	),
	"forget-fact": Type.Object(
		{
			type: Type.Literal("forget-fact"),
			fact: Type.String({ minLength: 1, maxLength: 100 }),
		},
		strict,
	),
	"undo-teaching": Type.Object(
		{
			type: Type.Literal("undo-teaching"),
			change: Type.String({ minLength: 1, maxLength: 100 }),
		},
		strict,
	),
	"choose-search": Type.Object(
		{
			type: Type.Literal("choose-search"),
			engine: Type.Union([Type.Literal("auto"), SearchEngineField]),
		},
		strict,
	),
	"set-search-key": Type.Object(
		{
			type: Type.Literal("set-search-key"),
			engine: SearchEngineField,
			key: Type.String({ pattern: "\\S", maxLength: 500 }),
		},
		strict,
	),
	"forget-search-key": Type.Object(
		{ type: Type.Literal("forget-search-key"), engine: SearchEngineField },
		strict,
	),
	hear: Type.Object(
		{
			type: Type.Literal("hear"),
			conversationId: ConversationIdField,
			words: Type.String({ maxLength: 20_000 }),
		},
		strict,
	),
	"stop-hearing": Type.Object(
		{
			type: Type.Literal("stop-hearing"),
			conversationId: ConversationIdField,
			send: Type.Boolean(),
		},
		strict,
	),
	"draft-answer": Type.Object(
		{
			type: Type.Literal("draft-answer"),
			conversationId: ConversationIdField,
			ask: Type.String({ minLength: 1, maxLength: 100 }),
			text: Type.String({ maxLength: 20_000 }),
		},
		strict,
	),
	"send-queued": Type.Object(
		{ type: Type.Literal("send-queued"), conversationId: ConversationIdField },
		strict,
	),
	"drop-queued": Type.Object(
		{ type: Type.Literal("drop-queued"), conversationId: ConversationIdField },
		strict,
	),
	"reset-background-model": Type.Object(
		{ type: Type.Literal("reset-background-model") },
		strict,
	),
	"turn-on-code": Type.Object({ type: Type.Literal("turn-on-code") }, strict),
	"turn-off-code": Type.Object({ type: Type.Literal("turn-off-code") }, strict),
	"clear-code-languages": Type.Object(
		{ type: Type.Literal("clear-code-languages") },
		strict,
	),
	"run-code": Type.Object(
		{
			type: Type.Literal("run-code"),
			conversationId: ConversationIdField,
			workspace: Type.String({ minLength: 1, maxLength: 40 }),
			mode: Type.Union([Type.Literal("run"), Type.Literal("check")]),
			// A record key schema keeps no length limits, so the file names are checked as property names.
			files: Type.Record(Type.String(), Type.String({ maxLength: 200_000 }), {
				propertyNames: Type.String({ minLength: 1, maxLength: 200 }),
			}),
		},
		strict,
	),
	"send-pad": Type.Object(
		{
			type: Type.Literal("send-pad"),
			conversationId: ConversationIdField,
			pad: Type.String({ minLength: 1, maxLength: 40 }),
			lines: Type.Array(Type.String({ maxLength: 2000 }), { maxItems: 60 }),
			handwriting: Type.Optional(
				Type.Object(
					{
						drawing: Type.Object(
							{
								strokes: Type.Array(
									Type.Object(
										{
											pen: Type.Union([
												Type.Literal("ink"),
												Type.Literal("accent"),
												Type.Literal("marker"),
											]),
											points: Type.Array(Type.Number(), {
												minItems: 3,
												maxItems: inkLimits.points * 3,
											}),
										},
										strict,
									),
									{ minItems: 1, maxItems: inkLimits.strokes },
								),
							},
							strict,
						),
						png: Type.Optional(
							Type.String({
								minLength: 1,
								maxLength: 4_000_000,
								pattern: "^[A-Za-z0-9+/]+=*$",
							}),
						),
					},
					strict,
				),
			),
		},
		strict,
	),
	"stop-lesson": Type.Object(
		{ type: Type.Literal("stop-lesson"), lesson: LessonIdField },
		strict,
	),
	"resume-lesson": Type.Object(
		{ type: Type.Literal("resume-lesson"), lesson: LessonIdField },
		strict,
	),
};
const checkers = Object.fromEntries(
	Object.entries(schemas).map(([type, schema]) => [type, Compile(schema)]),
);

/** What a screen asks the engine to do. Mirrors `schemas`, which validate it on the wire. */
export type Command =
	| {
			readonly type: "say";
			readonly conversationId: ConversationId;
			readonly text: string;
	  }
	| { readonly type: "stop"; readonly conversationId: ConversationId }
	| {
			readonly type: "sign-in";
			readonly provider: string;
			readonly method: SignInMethod;
	  }
	| { readonly type: "answer-sign-in"; readonly text: string }
	| { readonly type: "cancel-sign-in" }
	| { readonly type: "disconnect"; readonly provider: string }
	/** `role` picks what the model is for; the tutor when missing. */
	| {
			readonly type: "choose-model";
			readonly provider: string;
			readonly model: string;
			readonly role?: ModelRole;
	  }
	| {
			readonly type: "answer";
			readonly conversationId: ConversationId;
			readonly ask: string;
			readonly text: string;
			readonly dontKnow?: boolean;
	  }
	| { readonly type: "retry-reading"; readonly material: MaterialId }
	| { readonly type: "remove-material"; readonly material: MaterialId }
	/** A visual the tutor showed could not be drawn; the tutor hears why and gets one try to fix it. */
	| {
			readonly type: "report-visual";
			readonly conversationId: ConversationId;
			readonly name: string;
			readonly problem: string;
	  }
	/** The learner removes a fact the tutor kept about them. */
	| { readonly type: "forget-fact"; readonly fact: FactId }
	/** The learner takes back a teaching change they adopted. */
	| { readonly type: "undo-teaching"; readonly change: TeachingId }
	/**
	 * What the recognizer heard so far in this spoken turn, all of it each time (recognizers revise
	 * earlier words). The engine shows it as `listening` and works out sums from it.
	 */
	| {
			readonly type: "hear";
			readonly conversationId: ConversationId;
			readonly words: string;
	  }
	/** The learner stopped talking: `send` makes the words their message (with its sums), otherwise they are dropped. */
	| {
			readonly type: "stop-hearing";
			readonly conversationId: ConversationId;
			readonly send: boolean;
	  }
	/** What the learner typed in a question card they have not locked yet. */
	| {
			readonly type: "draft-answer";
			readonly conversationId: ConversationId;
			readonly ask: string;
			readonly text: string;
	  }
	/** Sends the queued spoken words as the learner's message. */
	| { readonly type: "send-queued"; readonly conversationId: ConversationId }
	/** Drops the queued spoken words. */
	| { readonly type: "drop-queued"; readonly conversationId: ConversationId }
	/** Background work goes back to the app's own choice of model. */
	| { readonly type: "reset-background-model" }
	/** Picks how the tutor searches the web, or `auto`. */
	| { readonly type: "choose-search"; readonly engine: "auto" | SearchEngineId }
	/** Saves a search engine's key after one search with it works, and picks that engine. */
	| {
			readonly type: "set-search-key";
			readonly engine: SearchEngineId;
			readonly key: string;
	  }
	| { readonly type: "forget-search-key"; readonly engine: SearchEngineId }
	/** Downloads the code runner and checks it; progress shows in the setup. */
	| { readonly type: "turn-on-code" }
	/** Stops a download, or removes the runner; downloaded languages stay until cleared. */
	| { readonly type: "turn-off-code" }
	/** Removes the downloaded languages; each downloads again on its next run. */
	| { readonly type: "clear-code-languages" }
	/**
	 * Runs the learner's files in a workspace: `run` with its command, `check` with the tutor's
	 * check, which also asks the tutor to reply. Answers once the run is done.
	 */
	| {
			readonly type: "run-code";
			readonly conversationId: ConversationId;
			readonly workspace: string;
			readonly mode: "run" | "check";
			readonly files: Readonly<Record<string, string>>;
	  }
	/**
	 * Sends the learner's working from a pad and asks the tutor to reply: typed lines in LaTeX,
	 * and handwriting as its strokes with a PNG of them, which is what the tutor sees.
	 */
	| {
			readonly type: "send-pad";
			readonly conversationId: ConversationId;
			readonly pad: string;
			readonly lines: readonly string[];
			readonly handwriting?: {
				readonly drawing: Drawing;
				readonly png?: string;
			};
	  }
	/** Leaves an open lesson halfway; what was learned so far stays, and the main chat picks up. */
	| { readonly type: "stop-lesson"; readonly lesson: LessonId }
	/** Goes back into a stopped lesson. */
	| { readonly type: "resume-lesson"; readonly lesson: LessonId };

export type CommandErrorCode =
	| "invalid-command"
	| "unknown-conversation"
	| "busy"
	| "not-connected"
	| "nothing-to-answer"
	| "unknown-provider"
	| "unknown-model"
	| "unknown-material"
	| "unreadable-material"
	| "unknown-ask"
	| "already-answered"
	| "unknown-lesson"
	| "lesson-not-open"
	| "lesson-not-stopped"
	| "unknown-fact"
	| "unknown-teaching"
	| "search-not-ready"
	| "key-rejected"
	| "unknown-visual"
	| "no-code-runner"
	| "nothing-queued";

export interface CommandError {
	readonly code: CommandErrorCode;
	readonly message: string;
}

export type CommandResult =
	| { readonly ok: true }
	| { readonly ok: false; readonly error: CommandError };

/** Validates untrusted input from the wire. The only way to turn unknown data into a `Command`. */
export function parseCommand(
	input: unknown,
): { ok: true; command: Command } | { ok: false; error: CommandError } {
	const type =
		input && typeof input === "object" && "type" in input
			? input.type
			: undefined;
	const checker =
		typeof type === "string" && Object.hasOwn(checkers, type)
			? checkers[type]
			: undefined;
	if (!checker) {
		return {
			ok: false,
			error: {
				code: "invalid-command",
				message: `unknown command type ${JSON.stringify(type ?? null)}`,
			},
		};
	}
	if (checker.Check(input)) {
		return { ok: true, command: input as Command };
	}
	const [first] = checker.Errors(input);
	// A field the command does not have fails the `false` schema, whose own message names nothing.
	const message =
		first?.keyword === "boolean" ? "is not allowed" : first?.message;
	return {
		ok: false,
		error: {
			code: "invalid-command",
			message: `${first?.instancePath || type}: ${message ?? "is not valid"}`,
		},
	};
}

/** Where a command came from. Screens send it as the `x-flawlezz-device` header; the Mac is the default. */
export type Device = "mac" | "phone";

/** Reads the device header; anything unknown counts as the Mac. */
export const deviceFrom = (header: string | null | undefined): Device =>
	header === "phone" ? "phone" : "mac";
