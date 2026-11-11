import type { AuthContext, AuthPrompt, MutableModels } from "@earendil-works/pi-ai";
import type { AiConnection, AiProviderId, Command, CommandResult, Setup, SignIn, SignInAsk } from "@flawlezz/protocol";
import { piTutorModel, type TutorModel } from "./model.ts";

/** A connectable AI provider and the model the tutor uses through it. */
export interface AiProviderSpec {
  /** Also the pi-ai provider id. */
  readonly id: AiProviderId;
  readonly name: string;
  readonly tutorModelId: string;
  /** Tries a new key. Throws a `ConnectProblem` the learner can act on when it does not work. */
  verify(key: string, signal: AbortSignal): Promise<void>;
}

/** A sign in failure explained in words for the learner. */
export class ConnectProblem extends Error {
  override readonly name = "ConnectProblem";
}

/** Keeps pi-ai from picking up keys from the environment: the app connects only what the learner set up. */
export const noAmbientAuth: AuthContext = { env: async () => undefined, fileExists: async () => false };

export type SetupCommand = Extract<Command, { type: "sign-in" | "answer-sign-in" | "cancel-sign-in" | "disconnect" }>;
export type SetupListener = (setup: Setup) => void;

export interface AiSetup {
  readonly setup: Setup;
  /** Calls `listener` with the current setup, then after every change. Returns the unsubscribe function. */
  subscribe(listener: SetupListener): () => void;
  /** Starts, answers, cancels or ends a connection. Sign in runs on; watch the setup for how it goes. */
  execute(command: SetupCommand): CommandResult;
  /** The tutor's model while connected. */
  tutorModel(): TutorModel | undefined;
}

export interface AiSetupOptions {
  /** Must store credentials in the keychain and use `noAmbientAuth`. Every provider in `providers` must be registered. */
  readonly models: MutableModels;
  readonly providers: readonly AiProviderSpec[];
}

/** The in-flight sign in: how to cancel it and the question it waits on. */
interface Flow {
  readonly controller: AbortController;
  answer?: (text: string) => void;
}

/**
 * Owns what the AI is connected to. Credentials live in the keychain through pi-ai's
 * credential store; this tracks which provider is connected and runs sign in, relaying
 * pi-ai's login questions to screens and their answers back.
 */
export async function startAiSetup({ models, providers }: AiSetupOptions): Promise<AiSetup> {
  const listeners = new Set<SetupListener>();
  let setup: Setup = { ai: { status: "unconnected" } };
  let flow: Flow | undefined;

  const publish = (ai: AiConnection) => {
    setup = { ai };
    for (const listener of listeners) listener(setup);
  };
  const connected = (provider: AiProviderSpec): AiConnection => ({
    status: "connected",
    provider: provider.id,
    providerName: provider.name,
    modelName: models.getModel(provider.id, provider.tutorModelId)?.name ?? provider.tutorModelId,
  });
  const updateSignIn = (change: (signIn: SignIn) => SignIn) => {
    if (setup.ai.status === "unconnected" && setup.ai.signIn) publish({ status: "unconnected", signIn: change(setup.ai.signIn) });
  };

  for (const provider of providers) {
    if (await models.checkAuth(provider.id)) {
      setup = { ai: connected(provider) };
      break;
    }
  }

  async function signIn(provider: AiProviderSpec, method: SignIn["method"], current: Flow): Promise<void> {
    const { signal } = current.controller;
    publish({ status: "unconnected", signIn: { provider: provider.id, method, phase: "waiting" } });
    try {
      await models.login(provider.id, method === "browser" ? "oauth" : "api_key", {
        signal,
        notify(event) {
          if (event.type === "auth_url") updateSignIn((s) => ({ ...s, browserUrl: event.url }));
        },
        prompt: (prompt) => ask(current, prompt),
      });
    } catch (error) {
      return finish(current, error);
    }
    try {
      updateSignIn(({ ask: _, ...s }) => ({ ...s, phase: "checking" }));
      const key = (await models.getAuth(provider.id))?.auth.apiKey;
      if (!key) throw new ConnectProblem(`${provider.name} sent no key back.`);
      await provider.verify(key, signal);
      signal.throwIfAborted();
    } catch (error) {
      await models.logout(provider.id).catch(() => {});
      return finish(current, error);
    }
    flow = undefined;
    publish(connected(provider));
  }

  /** Shows `prompt` until the learner answers it, the flow cancels it, or the sign in ends. */
  function ask(current: Flow, prompt: AuthPrompt): Promise<string> {
    const shown: SignInAsk = {
      kind: prompt.type === "secret" ? "secret" : prompt.type === "manual_code" ? "code" : "text",
      message: prompt.message,
      placeholder: "placeholder" in prompt ? prompt.placeholder : undefined,
    };
    return new Promise((resolve, reject) => {
      const signals = [current.controller.signal, prompt.signal].filter((s) => s !== undefined);
      const withdraw = () => {
        if (current.answer !== answer) return;
        current.answer = undefined;
        updateSignIn(({ ask: _, ...s }) => s);
        reject(new Error("the question was withdrawn"));
      };
      const answer = (text: string) => {
        current.answer = undefined;
        for (const signal of signals) signal.removeEventListener("abort", withdraw);
        updateSignIn(({ ask: _, ...s }) => s);
        resolve(text.trim());
      };
      if (signals.some((s) => s.aborted)) return reject(new Error("the question was withdrawn"));
      for (const signal of signals) signal.addEventListener("abort", withdraw, { once: true });
      current.answer = answer;
      updateSignIn((s) => ({ ...s, ask: shown }));
    });
  }

  function finish(current: Flow, error: unknown): void {
    if (flow !== current) return;
    flow = undefined;
    if (current.controller.signal.aborted) return publish({ status: "unconnected" });
    if (!(error instanceof ConnectProblem)) console.error("sign in failed:", error);
    publish({ status: "unconnected", problem: error instanceof ConnectProblem ? error.message : "The sign in did not finish. Try again." });
  }

  return {
    get setup() {
      return setup;
    },
    subscribe(listener) {
      listener(setup);
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    execute(command) {
      switch (command.type) {
        case "sign-in": {
          if (flow) return { ok: false, error: { code: "busy", message: "a sign in is already running" } };
          if (setup.ai.status === "connected") return { ok: false, error: { code: "busy", message: "already connected; disconnect first" } };
          const provider = providers.find((p) => p.id === command.provider);
          if (!provider) return { ok: false, error: { code: "invalid-command", message: `cannot connect "${command.provider}"` } };
          flow = { controller: new AbortController() };
          void signIn(provider, command.method, flow);
          return { ok: true };
        }
        case "answer-sign-in": {
          if (!flow?.answer) return { ok: false, error: { code: "nothing-to-answer", message: "the sign in is not asking anything" } };
          flow.answer(command.text);
          return { ok: true };
        }
        case "cancel-sign-in":
          flow?.controller.abort();
          return { ok: true };
        case "disconnect": {
          flow?.controller.abort();
          const ai = setup.ai;
          if (ai.status === "connected") {
            publish({ status: "unconnected" });
            void models.logout(ai.provider).catch((error) => console.error("could not forget the credential:", error));
          }
          return { ok: true };
        }
      }
    },
    tutorModel() {
      const ai = setup.ai;
      if (ai.status !== "connected") return undefined;
      const provider = providers.find((p) => p.id === ai.provider);
      const model = provider && models.getModel(provider.id, provider.tutorModelId);
      return model ? piTutorModel(models, model) : undefined;
    },
  };
}

type Fetch = (input: string, init: RequestInit) => Promise<Response>;

/** Checks an OpenRouter key against its key endpoint, which needs no credit. */
export function openRouterVerify(fetchImpl: Fetch = fetch): AiProviderSpec["verify"] {
  return async (key, signal) => {
    let response: Response;
    try {
      response = await fetchImpl("https://openrouter.ai/api/v1/key", { headers: { authorization: `Bearer ${key}` }, signal });
    } catch (error) {
      if (signal.aborted) throw error;
      throw new ConnectProblem("Could not reach OpenRouter to check the key. Try again in a moment.");
    }
    if (response.status === 401 || response.status === 403) throw new ConnectProblem("OpenRouter did not accept that key.");
    if (!response.ok) throw new ConnectProblem("Could not reach OpenRouter to check the key. Try again in a moment.");
  };
}
