import type { CodeRunPart, Message, MessageId } from "@flawlezz/protocol";

export interface Run {
  readonly id: MessageId;
  readonly part: CodeRunPart;
}

/** The runs of the workspace shown in message `shownIn`, oldest first: those after it, under its name. Showing it again starts over. */
export function runsOf(messages: readonly Message[], shownIn: MessageId): Run[] {
  const start = messages.findIndex((m) => m.id === shownIn);
  const shown = messages[start]?.parts[0];
  if (start < 0 || shown?.kind !== "visual") return [];
  const runs: Run[] = [];
  for (const message of messages.slice(start + 1)) {
    const part = message.parts[0];
    if (part?.kind === "visual" && part.name === shown.name) break;
    if (part?.kind === "code-run" && part.workspace === shown.name) runs.push({ id: message.id, part });
  }
  return runs;
}

export type Tone = "pass" | "fail" | "ok" | "error";

/** How a run went, in words: a headline for the result panel and a short chip for the chat. */
export function outcome({ mode, result }: CodeRunPart): { readonly tone: Tone; readonly headline: string; readonly chip: string } {
  if (!result.ok) return { tone: "error", headline: `Couldn't run it: ${result.error}`, chip: "Couldn't run" };
  if (result.timedOut) return { tone: "fail", headline: "Stopped: it ran past the time limit", chip: mode === "check" ? "Check: too long" : "Ran it: too long" };
  if (mode === "check") return result.exit === 0 ? { tone: "pass", headline: "Check passed", chip: "Check passed" } : { tone: "fail", headline: "Not yet: the check failed", chip: "Check: not yet" };
  return result.exit === 0
    ? { tone: "ok", headline: `Ran in ${Math.max(0.1, result.millis / 1000).toFixed(1)} s`, chip: "Ran it" }
    : { tone: "fail", headline: `Stopped with exit code ${result.exit}`, chip: `Ran it: exit ${result.exit}` };
}
