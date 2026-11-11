import Type from "typebox";
import { Compile } from "typebox/compile";
import type { ConversationId } from "./ids.ts";

const Say = Type.Object(
  { type: Type.Literal("say"), conversationId: Type.String({ minLength: 1 }), text: Type.String({ pattern: "\\S" }) },
  { additionalProperties: false },
);
const Stop = Type.Object({ type: Type.Literal("stop"), conversationId: Type.String({ minLength: 1 }) }, { additionalProperties: false });
const CommandSchema = Type.Union([Say, Stop]);
const checker = Compile(CommandSchema);

/** What a screen asks the engine to do. Mirrors `CommandSchema`, which validates it on the wire. */
export type Command =
  | { readonly type: "say"; readonly conversationId: ConversationId; readonly text: string }
  | { readonly type: "stop"; readonly conversationId: ConversationId };

export type CommandErrorCode = "invalid-command" | "unknown-conversation" | "busy";

export interface CommandError {
  readonly code: CommandErrorCode;
  readonly message: string;
}

export type CommandResult = { readonly ok: true } | { readonly ok: false; readonly error: CommandError };

/** Validates untrusted input from the wire. The only way to turn unknown data into a `Command`. */
export function parseCommand(input: unknown): { ok: true; command: Command } | { ok: false; error: CommandError } {
  if (checker.Check(input)) return { ok: true, command: input as Command };
  const first = checker.Errors(input)[0];
  const where = first?.instancePath || "command";
  return { ok: false, error: { code: "invalid-command", message: `${where}: ${first?.message ?? "is not a command"}` } };
}
