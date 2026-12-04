import type {
	Api,
	AuthContext,
	AuthEvent,
	AuthPrompt,
	Model,
	Models,
	MutableModels,
	Provider,
} from "@earendil-works/pi-ai";
import type {
	AiConnection,
	ChosenModel,
	Command,
	CommandResult,
	ConnectedProvider,
	ModelOption,
	ProviderOption,
	Setup,
	SignIn,
	SignInAsk,
	SignInOption,
} from "@flawlezz/protocol";
import type { SavedAi, SettingsStore } from "./settings.ts";
import type { Reader } from "./library/library.ts";
import { refuse } from "./refusal.ts";
import { piTutorModel, type TutorModel } from "./model.ts";
import { logProblem } from "./log.ts";
import { type Journal, journaledModel, noJournal } from "./journal.ts";

const makerPrefix = /^[^:]{1,40}:\s+/;
const refusedKey =
	/\b(401|403)\b|unauthori[sz]ed|forbidden|invalid.{0,20}(key|token|credential)|authentication|permission/i;
const noCredit = /\b402\b|credit|balance|quota|billing|payment|insufficient/i;
const unreachable =
	/fetch failed|network|ENOTFOUND|ECONNREFUSED|ETIMEDOUT|timed? ?out/i;

interface ModelRef {
	readonly provider: string;
	readonly id: string;
}

/** The in-flight sign in: how to cancel it and the question it waits on. */
interface Flow {
	readonly controller: AbortController;
	answer?: ((text: string) => void) | undefined;
}

/** The saved connection, read from today's shape or the one-provider shape saved before. */
function savedAi(saved: unknown): SavedAi {
	if (!saved || typeof saved !== "object") {
		return { providers: [] };
	}
	const old = saved as { provider?: unknown; model?: unknown };
	if (typeof old.provider === "string") {
		return {
			providers: [old.provider],
			...(typeof old.model === "string"
				? { model: { provider: old.provider, id: old.model } }
				: {}),
		};
	}
	const current = saved as Partial<SavedAi>;
	return {
		providers: Array.isArray(current.providers)
			? current.providers.filter((id) => typeof id === "string")
			: [],
		...(current.model ? { model: current.model } : {}),
		...(current.background ? { background: current.background } : {}),
	};
}

function signInOptions(provider: Provider): SignInOption[] {
	const options: SignInOption[] = [];
	const { oauth, apiKey } = provider.auth;
	if (oauth) {
		options.push({
			method: "account",
			label: oauth.loginLabel ?? `Sign in with ${provider.name}`,
			...(oauth.isSubscription ? { subscription: true as const } : {}),
		});
	}
	if (apiKey?.login) {
		options.push({ method: "key", label: apiKey.name });
	}
	return options;
}

/** Catalog names such as "Anthropic: Claude Sonnet 5.5" repeat the maker; the learner already picked the provider. */
function shortName(name: string): string {
	return name.replace(makerPrefix, "");
}

/** The kind of answer a question other than a choice takes. */
function inputKind(type: AuthPrompt["type"]): "secret" | "code" | "text" {
	if (type === "secret") {
		return "secret";
	}
	if (type === "manual_code") {
		return "code";
	}
	return "text";
}

/** A sign in failure explained in words for the learner. */
export class ConnectProblem extends Error {
	override readonly name = "ConnectProblem";
}

/** Keeps pi-ai from picking up keys from the environment: the app connects only what the learner set up. */
export const noAmbientAuth: AuthContext = {
	env: async () => undefined,
	fileExists: async () => false,
};

/** Tries a fresh credential against `model`. Throws a `ConnectProblem` when it does not work. */
export type CredentialCheck = (
	model: Model<Api>,
	signal: AbortSignal,
) => Promise<void>;

export type SetupCommand = Extract<
	Command,
	{
		type:
			| "sign-in"
			| "answer-sign-in"
			| "cancel-sign-in"
			| "disconnect"
			| "choose-model"
			| "reset-background-model";
	}
>;
/** The setup as far as the AI connection goes; the engine adds the rest. */
export type AiState = Omit<Setup, "search" | "code">;
export type AiStateListener = (state: AiState) => void;

export interface AiSetup {
	readonly setup: AiState;
	/** Calls `listener` with the current setup, then after every change. Returns the unsubscribe function. */
	readonly subscribe: (listener: AiStateListener) => () => void;
	/** Starts, answers, cancels or ends a connection, or picks the model. Sign in runs on; watch the setup. */
	readonly execute: (command: SetupCommand) => Promise<CommandResult>;
	/** The tutor's model while a model is picked. */
	readonly tutorModel: () => TutorModel | undefined;
	/** Models for background work while the learner talks, best first, ending with the tutor's model. Empty while unconnected. */
	readonly backgroundModels: () => readonly TutorModel[];
	/** The same model, set up to read material. */
	readonly reader: () => Reader | undefined;
	/** A connected provider's API key, for services billed to it, such as OpenRouter's web search. Undefined when it is not connected or signed in another way. */
	readonly apiKey: (provider: string) => Promise<string | undefined>;
}

export interface AiSetupOptions {
	/** Must keep credentials in the keychain and use `noAmbientAuth`. Every provider it holds is offered. */
	readonly models: MutableModels;
	readonly settings: SettingsStore;
	/** The tutor's model per provider id, used right after signing in. Providers without one ask the learner. */
	readonly defaults: Readonly<Record<string, string>>;
	/** Fast models for background work per provider id, best first. Providers without any use the tutor's model. */
	readonly backgroundDefaults?: Readonly<Record<string, readonly string[]>>;
	/** Defaults to one tiny request through the provider, see `requestCheck`. */
	readonly check?: CredentialCheck;
	/** Where every call to a model is recorded. Defaults to nowhere. */
	readonly journal?: Journal;
}

/**
 * Owns what the AI is connected to: any number of providers at once, and the tutor's model on
 * one of them. Credentials live in the keychain through pi-ai's credential store; which
 * providers are connected and the model live in settings. Runs sign in for any provider pi-ai
 * knows, relaying its questions to screens and their answers back.
 */
export async function startAiSetup({
	models,
	settings,
	defaults,
	backgroundDefaults = {},
	check = requestCheck(models),
	journal = noJournal,
}: AiSetupOptions): Promise<AiSetup> {
	const modelFor = (chosen: Model<Api>) =>
		journaledModel(
			piTutorModel(models, chosen),
			`${chosen.provider}/${chosen.id}`,
			journal,
		);
	const providers = models
		.getProviders()
		.filter((p) => p.getModels().length > 0 && signInOptions(p).length > 0);
	const offered: ProviderOption[] = providers
		.map((p) => ({ id: p.id, name: p.name, signIn: signInOptions(p) }))
		.sort((a, b) => a.name.localeCompare(b.name));
	const listeners = new Set<AiStateListener>();
	let connected: Provider[] = [];
	let model: ModelRef | undefined;
	/** The learner's pick for background work; missing means the default. */
	let background: ModelRef | undefined;
	let signing: { signIn?: SignIn; problem?: string } = {};
	let flow: Flow | undefined;

	const modelsOf = (provider: Provider): ModelOption[] =>
		provider.getModels().map((m) => ({ id: m.id, name: shortName(m.name) }));
	const shown = (chosen: Model<Api>): ChosenModel => ({
		provider: chosen.provider,
		id: chosen.id,
		name: shortName(chosen.name),
		seesImages: chosen.input.includes("image"),
	});
	const view = (): AiConnection => {
		const chosen = chosenModel();
		const [fast] = backgroundModels();
		return {
			connected: connected.map(
				(p): ConnectedProvider => ({
					id: p.id,
					name: p.name,
					models: modelsOf(p),
				}),
			),
			...(chosen ? { model: shown(chosen) } : {}),
			...(fast
				? {
						background: {
							...shown(fast),
							...(pickedBackground() ? {} : { automatic: true as const }),
						},
					}
				: {}),
			...(signing.signIn ? { signIn: signing.signIn } : {}),
			...(signing.problem ? { problem: signing.problem } : {}),
		};
	};
	const publish = () => {
		const ai = view();
		for (const listener of listeners) {
			listener({ providers: offered, ai });
		}
	};
	const updateSignIn = (change: (signIn: SignIn) => SignIn) => {
		if (!signing.signIn) {
			return;
		}
		signing = { signIn: change(signing.signIn) };
		publish();
	};
	/** The default model of the first connected provider that has one, for when the tutor needs a model again. */
	const fallbackModel = () =>
		connected.flatMap((p) => {
			const id = defaults[p.id];
			return id && models.getModel(p.id, id) ? [{ provider: p.id, id }] : [];
		})[0];
	const save = async () => {
		const ai: SavedAi = {
			providers: connected.map((p) => p.id),
			...(model ? { model } : {}),
			...(background ? { background } : {}),
		};
		await settings.write({ ...(await settings.read()), ai });
	};

	const initial = await settings.read();
	const deviceId = initial.deviceId ?? crypto.randomUUID();
	if (!initial.deviceId) {
		await settings.write({ ...initial, deviceId });
	}
	const saved = savedAi(initial.ai);
	for (const id of saved.providers) {
		const provider = providers.find((p) => p.id === id);
		// biome-ignore lint/performance/noAwaitInLoops: the keychain is asked one entry at a time, so the Mac shows at most one access prompt at once.
		if (provider && (await models.checkAuth(provider.id))) {
			connected.push(provider);
		}
	}
	const available = (ref: ModelRef | undefined) =>
		ref && connected.some((p) => p.id === ref.provider)
			? models.getModel(ref.provider, ref.id)
			: undefined;
	model = available(saved.model) ? saved.model : fallbackModel();
	background = available(saved.background) ? saved.background : undefined;

	async function signIn(
		provider: Provider,
		method: SignIn["method"],
		current: Flow,
	): Promise<void> {
		const { signal } = current.controller;
		signing = { signIn: { provider: provider.id, method, phase: "waiting" } };
		publish();
		try {
			await models.login(
				provider.id,
				method === "account" ? "oauth" : "api_key",
				{
					signal,
					notify: (event) => notify(event),
					prompt: (prompt) => ask(current, prompt),
				},
				{ agentName: "Flawlezz", getDeviceId: () => deviceId },
			);
		} catch (error) {
			return finish(current, error);
		}
		const modelId = defaults[provider.id];
		const first = modelId ? models.getModel(provider.id, modelId) : undefined;
		try {
			if (first) {
				updateSignIn(({ ask: _, ...s }) => ({ ...s, phase: "checking" }));
				await check(first, signal);
			}
			signal.throwIfAborted();
		} catch (error) {
			await models.logout(provider.id).catch(() => {
				// The sign in failed already; that failure is what the learner hears about.
			});
			return finish(current, error);
		}
		flow = undefined;
		connected = [...connected, provider];
		// A new provider does not move the tutor off the model it has; it gives one only to a tutor without.
		if (!model && first) {
			model = { provider: provider.id, id: first.id };
		}
		signing = {};
		await save();
		publish();
	}

	function notify(event: AuthEvent): void {
		switch (event.type) {
			case "auth_url":
				updateSignIn((s) => ({ ...s, browserUrl: event.url }));
				break;
			case "device_code":
				updateSignIn((s) => ({
					...s,
					deviceCode: { code: event.userCode, url: event.verificationUri },
				}));
				break;
			case "info":
			case "progress":
				updateSignIn((s) => ({ ...s, note: event.message }));
				break;
		}
	}

	/** Shows `prompt` until the learner answers it, the flow cancels it, or the sign in ends. */
	function ask(current: Flow, prompt: AuthPrompt): Promise<string> {
		const question: SignInAsk =
			prompt.type === "select"
				? {
						kind: "select",
						message: prompt.message,
						options: prompt.options.map(({ id, label, description }) => ({
							id,
							label,
							...(description ? { description } : {}),
						})),
					}
				: {
						kind: inputKind(prompt.type),
						message: prompt.message,
						...(prompt.placeholder ? { placeholder: prompt.placeholder } : {}),
					};
		return new Promise((resolve, reject) => {
			const signals = [current.controller.signal, prompt.signal].filter(
				(s) => s !== undefined,
			);
			const settle = () => {
				current.answer = undefined;
				for (const signal of signals) {
					signal.removeEventListener("abort", withdraw);
				}
				updateSignIn(({ ask: _, ...s }) => s);
			};
			const withdraw = () => {
				settle();
				reject(new Error("the question was withdrawn"));
			};
			if (signals.some((s) => s.aborted)) {
				return reject(new Error("the question was withdrawn"));
			}
			for (const signal of signals) {
				signal.addEventListener("abort", withdraw, { once: true });
			}
			current.answer = (text) => {
				settle();
				resolve(text.trim());
			};
			updateSignIn((s) => ({ ...s, ask: question }));
		});
	}

	function finish(current: Flow, error: unknown): void {
		if (flow !== current) {
			return;
		}
		flow = undefined;
		if (current.controller.signal.aborted) {
			signing = {};
		} else {
			if (!(error instanceof ConnectProblem)) {
				logProblem("sign in failed:", error);
			}
			signing = {
				problem:
					error instanceof ConnectProblem
						? error.message
						: "The sign in did not finish. Try again.",
			};
		}
		publish();
	}

	const chosenModel = () =>
		model ? models.getModel(model.provider, model.id) : undefined;
	const pickedBackground = () =>
		background
			? models.getModel(background.provider, background.id)
			: undefined;
	/** For background work, best first: the learner's pick, the tutor's provider's fast models, then the tutor's model. */
	const backgroundModels = (): Model<Api>[] => {
		const tutor = chosenModel();
		if (!tutor) {
			return [];
		}
		const fast = (backgroundDefaults[tutor.provider] ?? []).flatMap(
			(id) => models.getModel(tutor.provider, id) ?? [],
		);
		const all = [pickedBackground(), ...fast, tutor].filter(
			(candidate) => candidate !== undefined,
		);
		return all.filter(
			(candidate, index) =>
				all.findIndex(
					(other) =>
						other.provider === candidate.provider && other.id === candidate.id,
				) === index,
		);
	};

	type Of<T extends SetupCommand["type"]> = Extract<SetupCommand, { type: T }>;

	function startSignIn(command: Of<"sign-in">): CommandResult {
		if (flow) {
			return refuse("busy", "a sign in is already running");
		}
		const provider = providers.find((p) => p.id === command.provider);
		if (!provider) {
			return refuse("unknown-provider", `cannot connect "${command.provider}"`);
		}
		if (connected.includes(provider)) {
			return refuse("busy", `${provider.name} is already connected`);
		}
		if (!signInOptions(provider).some((o) => o.method === command.method)) {
			return refuse(
				"invalid-command",
				`${provider.name} has no ${command.method} sign in`,
			);
		}
		const current: Flow = { controller: new AbortController() };
		flow = current;
		signIn(provider, command.method, current).catch((error) =>
			logProblem("sign in failed:", error),
		);
		return { ok: true };
	}

	function answerSignIn(command: Of<"answer-sign-in">): CommandResult {
		if (!flow?.answer) {
			return refuse("nothing-to-answer", "the sign in is not asking anything");
		}
		flow.answer(command.text);
		return { ok: true };
	}

	async function disconnect(command: Of<"disconnect">): Promise<CommandResult> {
		const provider = connected.find((p) => p.id === command.provider);
		if (!provider) {
			return { ok: true };
		}
		connected = connected.filter((p) => p !== provider);
		if (model?.provider === provider.id) {
			model = fallbackModel();
		}
		if (background?.provider === provider.id) {
			background = undefined;
		}
		await save();
		publish();
		await models
			.logout(provider.id)
			.catch((error) => logProblem("could not forget the credential:", error));
		return { ok: true };
	}

	async function chooseModel(
		command: Of<"choose-model">,
	): Promise<CommandResult> {
		const provider = connected.find((p) => p.id === command.provider);
		if (!provider) {
			return refuse("not-connected", `connect ${command.provider} first`);
		}
		const chosen = models.getModel(provider.id, command.model);
		if (!chosen) {
			return refuse(
				"unknown-model",
				`${provider.name} has no model "${command.model}"`,
			);
		}
		if (command.role === "background") {
			background = { provider: provider.id, id: chosen.id };
		} else {
			model = { provider: provider.id, id: chosen.id };
		}
		await save();
		publish();
		return { ok: true };
	}

	async function execute(command: SetupCommand): Promise<CommandResult> {
		switch (command.type) {
			case "sign-in":
				return startSignIn(command);
			case "answer-sign-in":
				return answerSignIn(command);
			case "cancel-sign-in":
				flow?.controller.abort();
				return { ok: true };
			case "disconnect":
				return disconnect(command);
			case "reset-background-model":
				background = undefined;
				await save();
				publish();
				return { ok: true };
			case "choose-model":
				return chooseModel(command);
		}
	}

	return {
		get setup() {
			return { providers: offered, ai: view() };
		},
		subscribe(listener) {
			listener({ providers: offered, ai: view() });
			listeners.add(listener);
			return () => listeners.delete(listener);
		},
		execute,
		tutorModel() {
			const chosen = chosenModel();
			return chosen ? modelFor(chosen) : undefined;
		},
		backgroundModels() {
			return backgroundModels().map(modelFor);
		},
		reader() {
			const chosen = chosenModel();
			if (!chosen) {
				return;
			}
			const provider =
				models.getProvider(chosen.provider)?.name ?? chosen.provider;
			return {
				model: modelFor(chosen),
				sees: chosen.input.includes("image"),
				explain: (message) => explainFailure(provider, message).message,
			};
		},
		async apiKey(provider) {
			if (!connected.some((p) => p.id === provider)) {
				return;
			}
			return (await models.getAuth(provider))?.auth.apiKey || undefined;
		},
	};
}

/** Checks a credential with one tiny request: the only check that works the same for every provider. */
export function requestCheck(models: Models): CredentialCheck {
	return async (model, signal) => {
		const provider = models.getProvider(model.provider)?.name ?? model.provider;
		const reply = await models.completeSimple(
			model,
			{
				messages: [
					{
						role: "user",
						content: "Reply with the word OK.",
						timestamp: Date.now(),
					},
				],
			},
			{ signal, maxTokens: 256 },
		);
		if (signal.aborted) {
			throw signal.reason;
		}
		if (reply.stopReason === "error" || reply.stopReason === "aborted") {
			throw explainFailure(provider, reply.errorMessage ?? "");
		}
	};
}

/** Turns a provider's error into something the learner can act on. */
export function explainFailure(
	provider: string,
	message: string,
): ConnectProblem {
	if (refusedKey.test(message)) {
		return new ConnectProblem(`${provider} did not accept that key.`);
	}
	if (noCredit.test(message)) {
		return new ConnectProblem(
			`${provider} accepted the key, but the account has no credit left.`,
		);
	}
	if (unreachable.test(message)) {
		return new ConnectProblem(
			`Could not reach ${provider}. Check the internet connection and try again.`,
		);
	}
	const detail = (message.trim().split("\n")[0] ?? "").slice(0, 160);
	return new ConnectProblem(
		detail
			? `${provider} said: ${detail}`
			: `${provider} did not answer. Try again in a moment.`,
	);
}
