/**
 * What the app is connected to. The engine owns it and sends the whole value to screens on
 * every change; it is small, so there is no event folding as there is for conversations.
 */

/** AI providers a learner can connect. More join as their sign in is built. */
export type AiProviderId = "openrouter";

/** `browser`: one click sign in on the provider's site. `key`: paste a key made there. */
export type SignInMethod = "browser" | "key";

/** A question the sign in needs answered, such as the key itself. */
export interface SignInAsk {
  readonly kind: "secret" | "text" | "code";
  readonly message: string;
  readonly placeholder?: string;
}

/**
 * A sign in in progress. `waiting` is waiting for the learner (the browser, or `ask`);
 * `checking` is the engine trying the new credential.
 */
export interface SignIn {
  readonly provider: AiProviderId;
  readonly method: SignInMethod;
  readonly phase: "waiting" | "checking";
  /** The provider page to finish signing in on. */
  readonly browserUrl?: string;
  readonly ask?: SignInAsk;
}

export type AiConnection =
  | {
      readonly status: "unconnected";
      readonly signIn?: SignIn;
      /** Why the last sign in failed, in words for the learner. */
      readonly problem?: string;
    }
  | {
      readonly status: "connected";
      readonly provider: AiProviderId;
      readonly providerName: string;
      readonly modelName: string;
    };

export interface Setup {
  readonly ai: AiConnection;
}

export type SetupEvent = { readonly type: "setup"; readonly setup: Setup };

export const unconnectedSetup: Setup = { ai: { status: "unconnected" } };
