import type { Api, AuthContext, AuthEvent, AuthPrompt, Model, Models, MutableModels, Provider } from "@earendil-works/pi-ai";
import type { AiConnection, Command, CommandResult, ModelOption, ProviderOption, Setup, SignIn, SignInAsk, SignInOption } from "@flawlezz/protocol";
import type { SettingsStore } from "./settings.ts";
import type { Reader } from "./library/library.ts";
import { piTutorModel, type TutorModel } from "./model.ts";

/** A sign in failure explained in words for the learner. */
export class ConnectProblem extends Error {
  override readonly name = "ConnectProblem";
}

/** Keeps pi-ai from picking up keys from the environment: the app connects only what the learner set up. */
export const noAmbientAuth: AuthContext = { env: async () => undefined, fileExists: async () => false };

/** Tries a fresh credential against `model`. Throws a `ConnectProblem` when it does not work. */
export type CredentialCheck = (model: Model<Api>, signal: AbortSignal) => Promise<void>;

export type SetupCommand = Extract<Command, { type: "sign-in" | "answer-sign-in" | "cancel-sign-in" | "disconnect" | "choose-model" }>;
/** The setup as far as the AI connection goes; the engine adds the rest. */
export type AiState = Omit<Setup, "search" | "code">;
export type AiStateListener = (state: AiState) => void;

export interface AiSetup {
  readonly setup: AiState;
  /** Calls `listener` with the current setup, then after every change. Returns the unsubscribe function. */
  subscribe(listener: AiStateListener): () => void;
  /** Starts, answers, cancels or ends a connection, or picks the model. Sign in runs on; watch the setup. */
  execute(command: SetupCommand): Promise<CommandResult>;
  /** The tutor's model while connected and a model is picked. */
  tutorModel(): TutorModel | undefined;
  /** Models that work out sums while the learner talks, best first, ending with the tutor's model. Empty while unconnected. */
  sumsModels(): readonly TutorModel[];
  /** The same model, set up to read material. */
  reader(): Reader | undefined;
  /** The connected provider and its API key, for services billed to it, such as OpenRouter's web search. */
  apiKey(): Promise<{ readonly provider: string; readonly key: string } | undefined>;
}

export interface AiSetupOptions {
  /** Must keep credentials in the keychain and use `noAmbientAuth`. Every provider it holds is offered. */
  readonly models: MutableModels;
  readonly settings: SettingsStore;
  /** The tutor's model per provider id, used right after signing in. Providers without one ask the learner. */
  readonly defaults: Readonly<Record<string, string>>;
  /** Cheap fast models for sums per provider id, best first. Providers without any use the tutor's model. */
  readonly sumsDefaults?: Readonly<Record<string, readonly string[]>>;
  /** Defaults to one tiny request through the provider, see `requestCheck`. */
  readonly check?: CredentialCheck;
}

/** The in-flight sign in: how to cancel it and the question it waits on. */
interface Flow {
  readonly controller: AbortController;
  answer?: (text: string) => void;
}

/**
 * Owns what the AI is connected to. Credentials live in the keychain through pi-ai's
 * credential store; the chosen provider and model live in settings. Runs sign in for any
 * provider pi-ai knows, relaying its questions to screens and their answers back.
 */
export async function startAiSetup({ models, settings, defaults, sumsDefaults = {}, check = requestCheck(models) }: AiSetupOptions): Promise<AiSetup> {
  const providers = models.getProviders().filter((p) => p.getModels().length > 0 && signInOptions(p).length > 0);
  const offered: ProviderOption[] = providers
    .map((p) => ({ id: p.id, name: p.name, signIn: signInOptions(p) }))
    .sort((a, b) => a.name.localeCompare(b.name));
  const listeners = new Set<AiStateListener>();
  let ai: AiConnection = { status: "unconnected" };
  let flow: Flow | undefined;

  const publish = (next: AiConnection) => {
    ai = next;
    for (const listener of listeners) listener({ providers: offered, ai });
  };
  const modelsOf = (provider: Provider): ModelOption[] => provider.getModels().map((m) => ({ id: m.id, name: shortName(m.name) }));
  const connected = (provider: Provider, modelId: string | undefined): AiConnection => {
    const model = modelId ? models.getModel(provider.id, modelId) : undefined;
    return {
      status: "connected",
      provider: provider.id,
      providerName: provider.name,
      ...(model ? { model: { id: model.id, name: shortName(model.name) } } : {}),
      models: modelsOf(provider),
    };
  };
  const updateSignIn = (change: (signIn: SignIn) => SignIn) => {
    if (ai.status === "unconnected" && ai.signIn) publish({ status: "unconnected", signIn: change(ai.signIn) });
  };

  const initial = await settings.read();
  const deviceId = initial.deviceId ?? crypto.randomUUID();
  if (!initial.deviceId) await settings.write({ ...initial, deviceId });
  const saved = initial.ai;
  const savedProvider = saved && providers.find((p) => p.id === saved.provider);
  if (savedProvider && (await models.checkAuth(savedProvider.id))) ai = connected(savedProvider, saved.model ?? defaults[savedProvider.id]);

  async function signIn(provider: Provider, method: SignIn["method"], current: Flow): Promise<void> {
    const { signal } = current.controller;
    publish({ status: "unconnected", signIn: { provider: provider.id, method, phase: "waiting" } });
    try {
      await models.login(provider.id, method === "account" ? "oauth" : "api_key", { signal, notify: (event) => notify(event), prompt: (prompt) => ask(current, prompt) }, { agentName: "Flawlezz", getDeviceId: () => deviceId });
    } catch (error) {
      return finish(current, error);
    }
    const modelId = defaults[provider.id];
    const model = modelId ? models.getModel(provider.id, modelId) : undefined;
    try {
      if (model) {
        updateSignIn(({ ask: _, ...s }) => ({ ...s, phase: "checking" }));
        await check(model, signal);
      }
      signal.throwIfAborted();
      await settings.write({ ...(await settings.read()), ai: { provider: provider.id, ...(model ? { model: model.id } : {}) } });
    } catch (error) {
      await models.logout(provider.id).catch(() => {});
      return finish(current, error);
    }
    flow = undefined;
    publish(connected(provider, model?.id));
  }

  function notify(event: AuthEvent): void {
    switch (event.type) {
      case "auth_url":
        return updateSignIn((s) => ({ ...s, browserUrl: event.url }));
      case "device_code":
        return updateSignIn((s) => ({ ...s, deviceCode: { code: event.userCode, url: event.verificationUri } }));
      case "info":
      case "progress":
        return updateSignIn((s) => ({ ...s, note: event.message }));
    }
  }

  /** Shows `prompt` until the learner answers it, the flow cancels it, or the sign in ends. */
  function ask(current: Flow, prompt: AuthPrompt): Promise<string> {
    const shown: SignInAsk =
      prompt.type === "select"
        ? { kind: "select", message: prompt.message, options: prompt.options.map(({ id, label, description }) => ({ id, label, ...(description ? { description } : {}) })) }
        : { kind: prompt.type === "secret" ? "secret" : prompt.type === "manual_code" ? "code" : "text", message: prompt.message, ...(prompt.placeholder ? { placeholder: prompt.placeholder } : {}) };
    return new Promise((resolve, reject) => {
      const signals = [current.controller.signal, prompt.signal].filter((s) => s !== undefined);
      const settle = () => {
        current.answer = undefined;
        for (const signal of signals) signal.removeEventListener("abort", withdraw);
        updateSignIn(({ ask: _, ...s }) => s);
      };
      const withdraw = () => {
        settle();
        reject(new Error("the question was withdrawn"));
      };
      if (signals.some((s) => s.aborted)) return reject(new Error("the question was withdrawn"));
      for (const signal of signals) signal.addEventListener("abort", withdraw, { once: true });
      current.answer = (text) => {
        settle();
        resolve(text.trim());
      };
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

  const chosenModel = () => (ai.status === "connected" && ai.model ? models.getModel(ai.provider, ai.model.id) : undefined);

  return {
    get setup() {
      return { providers: offered, ai };
    },
    subscribe(listener) {
      listener({ providers: offered, ai });
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
    async execute(command) {
      switch (command.type) {
        case "sign-in": {
          if (flow) return { ok: false, error: { code: "busy", message: "a sign in is already running" } };
          if (ai.status === "connected") return { ok: false, error: { code: "busy", message: "already connected; disconnect first" } };
          const provider = providers.find((p) => p.id === command.provider);
          if (!provider) return { ok: false, error: { code: "unknown-provider", message: `cannot connect "${command.provider}"` } };
          if (!signInOptions(provider).some((o) => o.method === command.method)) {
            return { ok: false, error: { code: "invalid-command", message: `${provider.name} has no ${command.method} sign in` } };
          }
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
          if (ai.status !== "connected") return { ok: true };
          const { provider } = ai;
          publish({ status: "unconnected" });
          const { ai: _, ...rest } = await settings.read();
          await settings.write(rest);
          await models.logout(provider).catch((error) => console.error("could not forget the credential:", error));
          return { ok: true };
        }
        case "choose-model": {
          if (ai.status !== "connected") return { ok: false, error: { code: "not-connected", message: "connect an AI model first" } };
          const provider = providers.find((p) => p.id === (ai as { provider: string }).provider)!;
          const model = models.getModel(provider.id, command.model);
          if (!model) return { ok: false, error: { code: "unknown-model", message: `${provider.name} has no model "${command.model}"` } };
          await settings.write({ ...(await settings.read()), ai: { provider: provider.id, model: model.id } });
          publish(connected(provider, model.id));
          return { ok: true };
        }
      }
    },
    tutorModel() {
      const model = chosenModel();
      return model ? piTutorModel(models, model) : undefined;
    },
    sumsModels() {
      if (ai.status !== "connected") return [];
      const provider = ai.provider;
      const tutor = chosenModel();
      const fast = (sumsDefaults[provider] ?? []).flatMap((id) => models.getModel(provider, id) ?? []);
      return [...fast, ...(tutor && !fast.some((m) => m.id === tutor.id) ? [tutor] : [])].map((model) => piTutorModel(models, model));
    },
    reader() {
      const model = chosenModel();
      if (!model) return undefined;
      const provider = models.getProvider(model.provider)?.name ?? model.provider;
      return { model: piTutorModel(models, model), sees: model.input.includes("image"), explain: (message) => explainFailure(provider, message).message };
    },
    async apiKey() {
      if (ai.status !== "connected") return undefined;
      const key = (await models.getAuth(ai.provider))?.auth.apiKey;
      return key ? { provider: ai.provider, key } : undefined;
    },
  };
}

function signInOptions(provider: Provider): SignInOption[] {
  const options: SignInOption[] = [];
  const { oauth, apiKey } = provider.auth;
  if (oauth) options.push({ method: "account", label: oauth.loginLabel ?? `Sign in with ${provider.name}`, ...(oauth.isSubscription ? { subscription: true as const } : {}) });
  if (apiKey?.login) options.push({ method: "key", label: apiKey.name });
  return options;
}

/** Catalog names such as "Anthropic: Claude Sonnet 5.5" repeat the maker; the learner already picked the provider. */
function shortName(name: string): string {
  return name.replace(/^[^:]{1,40}:\s+/, "");
}

/** Checks a credential with one tiny request: the only check that works the same for every provider. */
export function requestCheck(models: Models): CredentialCheck {
  return async (model, signal) => {
    const provider = models.getProvider(model.provider)?.name ?? model.provider;
    const reply = await models.completeSimple(model, { messages: [{ role: "user", content: "Reply with the word OK.", timestamp: Date.now() }] }, { signal, maxTokens: 256 });
    if (signal.aborted) throw signal.reason;
    if (reply.stopReason === "error" || reply.stopReason === "aborted") throw explainFailure(provider, reply.errorMessage ?? "");
  };
}

/** Turns a provider's error into something the learner can act on. */
export function explainFailure(provider: string, message: string): ConnectProblem {
  if (/\b(401|403)\b|unauthori[sz]ed|forbidden|invalid.{0,20}(key|token|credential)|authentication|permission/i.test(message)) {
    return new ConnectProblem(`${provider} did not accept that key.`);
  }
  if (/\b402\b|credit|balance|quota|billing|payment|insufficient/i.test(message)) {
    return new ConnectProblem(`${provider} accepted the key, but the account has no credit left.`);
  }
  if (/fetch failed|network|ENOTFOUND|ECONNREFUSED|ETIMEDOUT|timed? ?out/i.test(message)) {
    return new ConnectProblem(`Could not reach ${provider}. Check the internet connection and try again.`);
  }
  const detail = message.trim().split("\n")[0]!.slice(0, 160);
  return new ConnectProblem(detail ? `${provider} said: ${detail}` : `${provider} did not answer. Try again in a moment.`);
}
