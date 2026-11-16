/**
 * The engine's log of problems. It goes to stderr, which the Mac shell reads; stdout is kept for the
 * events the shell acts on, such as `ready`.
 */
export function logProblem(...parts: readonly unknown[]): void {
	// biome-ignore lint/suspicious/noConsole: stderr is the engine's log channel; the Mac shell reads it.
	console.error(...parts);
}
