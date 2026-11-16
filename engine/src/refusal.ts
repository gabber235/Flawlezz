import type { CommandErrorCode, CommandResult } from "@flawlezz/protocol";

/** A command that was understood but cannot be done now, with the reason in words. */
export function refuse(
	code: CommandErrorCode,
	message: string,
): Extract<CommandResult, { ok: false }> {
	return { ok: false, error: { code, message } };
}
