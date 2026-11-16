import type { AiConnection, SignInAsk, SignInMethod } from "@flawlezz/protocol";

/** What one step of a sign in shows, whatever the provider. */
export type SignInStep =
	| { readonly kind: "starting"; readonly note?: string }
	| { readonly kind: "ask"; readonly ask: SignInAsk }
	| {
			readonly kind: "browser";
			readonly url: string;
			readonly canPaste: boolean;
	  }
	| { readonly kind: "device"; readonly code: string; readonly url: string }
	| { readonly kind: "checking" };

/** What a sign in shows: the providers to choose from, or the step a sign in is at. */
export type ConnectStage =
	| { readonly stage: "choose"; readonly problem?: string | undefined }
	| {
			readonly stage: "signing-in";
			readonly provider: string;
			readonly method: SignInMethod;
			readonly step: SignInStep;
	  };

export function connectStage(
	ai: Pick<AiConnection, "signIn" | "problem">,
): ConnectStage {
	const { signIn } = ai;
	if (!signIn) {
		return ai.problem
			? { stage: "choose", problem: ai.problem }
			: { stage: "choose" };
	}
	const at = (step: SignInStep): ConnectStage => ({
		stage: "signing-in",
		provider: signIn.provider,
		method: signIn.method,
		step,
	});
	if (signIn.phase === "checking") {
		return at({ kind: "checking" });
	}
	if (signIn.deviceCode) {
		return at({ kind: "device", ...signIn.deviceCode });
	}
	// A code question next to a browser page is the fallback for a browser on another device.
	if (signIn.browserUrl && (!signIn.ask || signIn.ask.kind === "code")) {
		return at({
			kind: "browser",
			url: signIn.browserUrl,
			canPaste: signIn.ask?.kind === "code",
		});
	}
	if (signIn.ask) {
		return at({ kind: "ask", ask: signIn.ask });
	}
	return at(
		signIn.note
			? { kind: "starting", note: signIn.note }
			: { kind: "starting" },
	);
}
