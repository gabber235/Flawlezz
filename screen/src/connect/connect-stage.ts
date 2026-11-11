import type { AiConnection } from "@flawlezz/protocol";

/** What the connect page shows for an unconnected AI. */
export type ConnectStage =
  | { readonly stage: "choose"; readonly problem?: string }
  | { readonly stage: "starting" }
  | { readonly stage: "browser"; readonly url?: string; readonly canPaste?: true }
  | { readonly stage: "key" }
  | { readonly stage: "checking" };

export function connectStage(ai: Extract<AiConnection, { status: "unconnected" }>): ConnectStage {
  const { signIn } = ai;
  if (!signIn) return ai.problem ? { stage: "choose", problem: ai.problem } : { stage: "choose" };
  if (signIn.phase === "checking") return { stage: "checking" };
  if (signIn.method === "key") return signIn.ask ? { stage: "key" } : { stage: "starting" };
  return {
    stage: "browser",
    ...(signIn.browserUrl ? { url: signIn.browserUrl } : {}),
    ...(signIn.ask?.kind === "code" ? { canPaste: true as const } : {}),
  };
}
