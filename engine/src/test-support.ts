import type { Message } from "@earendil-works/pi-ai";
import {
	type ApiKeyAuth,
	type AssistantMessage,
	createModels,
	envApiKeyAuth,
	type OAuthAuth,
} from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxProvider,
	fauxToolCall,
	type RegisterFauxProviderOptions,
} from "@earendil-works/pi-ai/providers/faux";
import { getCurrentTools } from "@earendil-works/pi-ai/utils/transcript";
import type { ConversationEvent, ConversationId } from "@flawlezz/protocol";
import {
	type AiSetup,
	type AiState,
	ConnectProblem,
	noAmbientAuth,
	startAiSetup,
} from "./ai-setup.ts";
import type { CodeRunner, RunRequest } from "./code-runner.ts";
import type { CodeService } from "./code-setup.ts";
import { type Keychain, keychainCredentials } from "./credentials.ts";
import { createEngine, type Engine } from "./engine.ts";
import { type MaterialLibrary, openLibrary } from "./library/library.ts";
import { memoryLibraryStore } from "./library/store.ts";
import { memorySettings, type Settings } from "./settings.ts";
import type { OpenSources } from "./sources.ts";
import { startWebSearch, type WebSearch } from "./web-search.ts";
import type { Journal, JournalEntry } from "./journal.ts";

/** A network that is never reachable, so tests never touch the real one. */
const offlineFetch = (() =>
	Promise.reject(new Error("offline"))) as unknown as typeof fetch;

/** A code service that is ready with `runner` and ignores settings commands. */
function readyCode(runner: CodeRunner): CodeService {
	const setup = { status: "ready", languages: [] } as const;
	return {
		setup,
		subscribe(listener) {
			listener(setup);
			return () => {
				// Nothing to stop: this setup never changes.
			};
		},
		execute: async () => ({ ok: true }),
		runner,
	};
}

function imagesOf(content: unknown): { images?: number } {
	const images = Array.isArray(content)
		? content.filter(
				(part) => part && typeof part === "object" && part.type === "image",
			).length
		: 0;
	return images > 0 ? { images } : {};
}

function textOf(content: unknown): string {
	if (typeof content === "string") {
		return content;
	}
	if (!Array.isArray(content)) {
		return "";
	}
	return content
		.map((part) =>
			part && typeof part === "object" && "text" in part
				? String(part.text)
				: "",
		)
		.join("");
}

/** A keychain kept in a map, so tests never touch the real one. */
export function memoryKeychain(): Keychain & {
	readonly entries: Map<string, string>;
} {
	const entries = new Map<string, string>();
	return {
		entries,
		get: async ({ name }) => entries.get(name) ?? null,
		set: ({ name, value }) => {
			entries.set(name, value);
			return Promise.resolve();
		},
		delete: async ({ name }) => entries.delete(name),
	};
}

/** A context reduced to what tests assert on. */
export interface SeenContext {
	readonly systemPrompt?: string | undefined;
	/** `images` counts the pictures in a message, when it has any. */
	readonly messages: readonly {
		readonly role: string;
		readonly text: string;
		readonly images?: number;
	}[];
}

/** Replies to a model that listens: in order, or worked out from the prompt with what was heard. */
export type Heard =
	| readonly AssistantMessage[]
	| ((prompt: string) => AssistantMessage);

/** The next reply of a listening model's script, or the one it works out for `prompt`. */
function reply(
	script: AssistantMessage[] | ((prompt: string) => AssistantMessage),
	prompt: string,
): AssistantMessage | undefined {
	return typeof script === "function" ? script(prompt) : script.shift();
}

export interface TestAiOptions {
	/** Where model calls (and, for an engine, what happens in conversations) are recorded. */
	readonly journal?: Journal;
	/** The tutor's replies, in order. */
	readonly responses?: readonly AssistantMessage[];
	/** The lesson tutor's replies, in order; lessons run beside the main chat, so they have their own script. */
	readonly lessonResponses?: readonly AssistantMessage[];
	/**
	 * The sums model's replies while the learner talks, in order; it runs beside the tutor, so it
	 * has its own script. A function instead answers what it is asked each time, as a model reacts
	 * to the words heard so far.
	 */
	readonly sums?: Heard;
	/** The answer model's replies while the learner talks with a question card open, in order, or a function as for `sums`. */
	readonly answers?: Heard;
	/** The background model's tidied words for spoken messages, in order. */
	readonly tidies?: readonly AssistantMessage[];
	/** Ideas the model notes for each section it reads, in order. Defaults to none. */
	readonly reads?: readonly (readonly string[])[];
	readonly fauxOptions?: Omit<
		RegisterFauxProviderOptions,
		"provider" | "models"
	>;
	/** Already connected to the faux OpenRouter when the engine starts: a key in the keychain and the choice in settings. */
	readonly connected?: boolean;
	/** Fast models per provider for background work, like the app's own `backgroundModelDefaults`. Defaults to none. */
	readonly backgroundDefaults?: Readonly<Record<string, readonly string[]>>;
	/** What settings hold for the connection when `connected`, for reading shapes older versions saved. */
	readonly savedAi?: unknown;
	/** Makes the credential check fail, as a provider does for a wrong key. */
	readonly rejectKeys?: boolean;
	/** The tutor model's name, as the screen shows it. Defaults to "Faux: Test Tutor". */
	readonly tutor?: string;
	/** The faux OpenRouter's other models, beside the tutor. Defaults to one, "Other Model". */
	readonly otherModels?: readonly {
		readonly id: string;
		readonly name: string;
	}[];
}

export interface TestAi {
	readonly ai: AiSetup;
	readonly keychain: ReturnType<typeof memoryKeychain>;
	readonly settings: ReturnType<typeof memorySettings>;
	/** Models the credential check ran against, in order. */
	readonly checked: string[];
	/** What the model was shown on each call. */
	readonly contexts: SeenContext[];
	/** The tools the tutor was offered on each call, by name, alongside `contexts`. */
	readonly toolNames: string[][];
	/** The prompt the sums model got on each call. */
	readonly sumsPrompts: string[];
	/** What the answer model was asked, in order. */
	readonly answerPrompts: string[];
	/** The spoken words the background model was asked to tidy, in order. */
	readonly tidyPrompts: string[];
	/** Plays the provider's page: the learner approves in the browser and it redirects back. */
	readonly browser: { finish: (key: string) => void };
	/** The installation id each account sign in was given. */
	readonly deviceIds: (string | undefined)[];
}

/**
 * The real AI setup and pi-ai model collection with two faux providers: "openrouter", with
 * both sign in methods and a default model, and "bedrock", which asks a region and then a
 * key, and has no default. Replies come from `responses`.
 */
export async function testAi({
	responses = [],
	lessonResponses = [],
	sums = [],
	answers = [],
	tidies = [],
	reads = [],
	fauxOptions = {},
	connected = false,
	backgroundDefaults = {},
	savedAi = {
		providers: ["openrouter"],
		model: { provider: "openrouter", id: "tutor" },
	},
	rejectKeys = false,
	tutor = "Faux: Test Tutor",
	otherModels = [{ id: "other", name: "Other Model" }],
	journal,
}: TestAiOptions = {}): Promise<TestAi> {
	const contexts: SeenContext[] = [];
	const toolNames: string[][] = [];
	const sumsPrompts: string[] = [];
	const sumsReplies = typeof sums === "function" ? sums : [...sums];
	const answerPrompts: string[] = [];
	const answerReplies = typeof answers === "function" ? answers : [...answers];
	const tidyPrompts: string[] = [];
	const tidyReplies = [...tidies];
	const deviceIds: (string | undefined)[] = [];
	const faux = fauxProvider({
		...fauxOptions,
		provider: "openrouter",
		models: [
			{ id: "tutor", name: tutor },
			...otherModels.map((model) => ({ ...model, input: ["text" as const] })),
		],
	});
	// Reading and the tutor share the model; each call is routed to its own script.
	const replies = [...responses];
	const lessonReplies = [...lessonResponses];
	const noted = [...reads];
	const route = (context: {
		messages: readonly Message[];
	}): AssistantMessage => {
		if (
			getCurrentTools([...context.messages]).some(
				(tool) => tool.name === "note_ideas",
			)
		) {
			const titles = noted.shift() ?? [];
			return fauxAssistantMessage(
				fauxToolCall("note_ideas", {
					ideas: titles.map((title) => ({
						title,
						summary: `About ${title}.`,
						region: "Testing",
						island: "Software",
						needs: [],
					})),
				}),
				{ stopReason: "toolUse" },
			);
		}
		if (
			getCurrentTools([...context.messages]).some(
				(tool) => tool.name === "show_sums",
			)
		) {
			const prompt = textOf(context.messages.at(-1)?.content);
			sumsPrompts.push(prompt);
			return (
				reply(sumsReplies, prompt) ??
				fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "No more faux sums queued",
				})
			);
		}
		if (
			getCurrentTools([...context.messages]).some(
				(tool) => tool.name === "show_answer",
			)
		) {
			const prompt = textOf(context.messages.at(-1)?.content);
			answerPrompts.push(prompt);
			return (
				reply(answerReplies, prompt) ??
				fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "No more faux answers queued",
				})
			);
		}
		if (
			getCurrentTools([...context.messages]).some(
				(tool) => tool.name === "show_tidied",
			)
		) {
			tidyPrompts.push(textOf(context.messages.at(-1)?.content));
			return (
				tidyReplies.shift() ??
				fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "No more faux tidies queued",
				})
			);
		}
		// pi-ai hands providers the system prompt as the first message.
		const seen = context.messages.map((m) => ({
			role: m.role,
			text: textOf(m.content),
			...imagesOf(m.content),
		}));
		const systemPrompt = seen.find((m) => m.role === "system")?.text;
		contexts.push({
			systemPrompt,
			messages: seen.filter((m) => m.role !== "system"),
		});
		toolNames.push(
			getCurrentTools([...context.messages]).map((tool) => tool.name),
		);
		const script = systemPrompt?.includes("You are in a lesson now")
			? lessonReplies
			: replies;
		return (
			script.shift() ??
			fauxAssistantMessage("", {
				stopReason: "error",
				errorMessage: "No more faux responses queued",
			})
		);
	};
	faux.setResponses(Array.from({ length: 200 }, () => route));
	const bedrock = fauxProvider({
		provider: "bedrock",
		models: [{ id: "claude", name: "Claude on Bedrock" }],
	});

	let finishInBrowser: (key: string) => void = () => {
		throw new Error("no browser sign in is running");
	};
	const oauth: OAuthAuth = {
		name: "Test OAuth",
		loginLabel: "Sign in with OpenRouter",
		async login(interaction, options) {
			deviceIds.push(options?.getDeviceId?.());
			interaction.notify({
				type: "auth_url",
				url: "https://openrouter.test/auth",
			});
			const callback = new AbortController();
			const fromBrowser = new Promise<string>((resolve) => {
				finishInBrowser = resolve;
			});
			const pasted = interaction.prompt({
				type: "manual_code",
				message: "Paste the code",
				signal: callback.signal,
			});
			// Like pi-ai's own flows: once the browser comes back, the paste question is withdrawn.
			const key = await Promise.race([fromBrowser, pasted]).finally(() =>
				callback.abort(),
			);
			return {
				type: "oauth",
				access: key,
				refresh: "",
				expires: Number.MAX_SAFE_INTEGER,
			};
		},
		refresh: async (credential) => credential,
		toAuth: async (credential) => ({ apiKey: credential.access }),
	};
	const regionThenKey: ApiKeyAuth = {
		name: "AWS credentials",
		async login(interaction) {
			const region = await interaction.prompt({
				type: "select",
				message: "Region",
				options: [
					{ id: "eu", label: "Europe" },
					{ id: "us", label: "United States" },
				],
			});
			const key = await interaction.prompt({
				type: "secret",
				message: "Access key",
			});
			// biome-ignore lint/style/useNamingConvention: an environment variable, named as AWS names it.
			return { type: "api_key", key, env: { AWS_REGION: region } };
		},
		resolve: async ({ credential }) =>
			credential?.key ? { auth: { apiKey: credential.key } } : undefined,
	};

	const keychain = memoryKeychain();
	const settings = memorySettings();
	if (connected) {
		await keychain.set({
			service: "app.flawlezz",
			name: "openrouter",
			value: JSON.stringify({ type: "api_key", key: "sk-stored" }),
		});
		await settings.write({ ai: savedAi as Settings["ai"] });
	}
	const models = createModels({
		credentials: keychainCredentials({
			keychain,
			providerIds: ["openrouter", "bedrock"],
		}),
		authContext: noAmbientAuth,
	});
	models.setProvider({
		...faux.provider,
		name: "OpenRouter",
		auth: {
			apiKey: envApiKeyAuth("OpenRouter API key", ["OPENROUTER_API_KEY"]),
			oauth,
		},
	});
	models.setProvider({
		...bedrock.provider,
		name: "Amazon Bedrock",
		auth: { apiKey: regionThenKey },
	});

	const checked: string[] = [];
	const ai = await startAiSetup({
		models,
		settings,
		defaults: { openrouter: "tutor" },
		backgroundDefaults,
		...(journal ? { journal } : {}),
		check(model) {
			checked.push(model.id);
			return rejectKeys
				? Promise.reject(
						new ConnectProblem("OpenRouter did not accept that key."),
					)
				: Promise.resolve();
		},
	});
	return {
		ai,
		keychain,
		settings,
		checked,
		contexts,
		toolNames,
		sumsPrompts,
		answerPrompts,
		tidyPrompts,
		deviceIds,
		browser: { finish: (key) => finishInBrowser(key) },
	};
}

/** A library in memory that reads with `ai`'s model, with ids L1, L2, ... */
export function testLibrary(ai: AiSetup): Promise<MaterialLibrary> {
	let next = 0;
	return openLibrary({
		store: memoryLibraryStore(),
		reader: () => ai.reader(),
		newId: () => `L${++next}`,
	});
}

/** Web search with nothing set up, on a network that is never reachable. */
export const testSearch = (ai: AiSetup) =>
	startWebSearch({
		keychain: memoryKeychain(),
		settings: memorySettings(),
		apiKey: (provider) => ai.apiKey(provider),
		fetch: offlineFetch,
	});

/** Open sources that are never reachable, so tests never touch the network. */
export const offlineSources: OpenSources = {
	search: () => Promise.reject(new Error("offline")),
	read: () => Promise.reject(new Error("offline")),
};

/** A journal in memory, for checking what was recorded. */
export function memoryJournal(): Journal & {
	readonly entries: JournalEntry[];
} {
	const entries: JournalEntry[] = [];
	return {
		entries,
		record: (entry) => entries.push(entry),
		flushed: () => Promise.resolve(),
	};
}

/** An engine on the faux OpenRouter (connected unless told otherwise), with message ids m1, m2, ... */
export async function testEngine({
	now,
	sources = offlineSources,
	code,
	connected = true,
	known,
	journal,
	...options
}: TestAiOptions & {
	readonly now?: () => number;
	readonly sources?: OpenSources;
	readonly code?: CodeRunner;
	/** What the learner already knows; the engine reads it when it starts. */
	readonly known?: (library: MaterialLibrary) => void;
} = {}): Promise<
	TestAi & { engine: Engine; library: MaterialLibrary; search: WebSearch }
> {
	const test = await testAi({
		...options,
		connected,
		...(journal ? { journal } : {}),
	});
	const library = await testLibrary(test.ai);
	known?.(library);
	let next = 0;
	const search = await testSearch(test.ai);
	return {
		...test,
		library,
		search,
		engine: createEngine({
			ai: test.ai,
			library,
			newId: () => `m${++next}`,
			now,
			search,
			sources,
			...(code ? { code: readyCode(code) } : {}),
			...(journal ? { journal } : {}),
		}),
	};
}

/**
 * A code runner that answers every run with "3.0" (and fails a run of check.py), keeps what it
 * was asked, and holds each run until `finish` while `held`.
 */
export function scriptedRunner(available = true) {
	const asked: RunRequest[] = [];
	let release = () => {
		// Nothing is held until a run waits.
	};
	const control = { held: false, finish: () => release() };
	const runner: CodeRunner = {
		availability: available
			? { available: true }
			: { available: false, reason: "no VMs here" },
		async run(request) {
			asked.push(request);
			// biome-ignore lint/suspicious/noUnnecessaryConditions: tests set `held` from outside to hold runs.
			if (control.held) {
				await new Promise<void>((resolve) => {
					release = resolve;
				});
			}
			return {
				ok: true,
				outcome: {
					exit: request.command[1] === "check.py" ? 1 : 0,
					stdout: "3.0\n",
					stderr: request.command[1] === "check.py" ? "AssertionError\n" : "",
					truncated: false,
					timedOut: false,
					millis: 90,
				},
			};
		},
	};
	return { runner, asked, control };
}

/** Resolves with the first setup, current or later, that satisfies `matches`. */
export function setupWhere(
	ai: AiSetup,
	matches: (setup: AiState) => boolean,
): Promise<AiState> {
	return new Promise((resolve) => {
		let stop: (() => void) | undefined;
		let done = false;
		stop = ai.subscribe((setup) => {
			if (done || !matches(setup)) {
				return;
			}
			done = true;
			stop?.();
			resolve(setup);
		});
		if (done) {
			stop();
		}
	});
}

/** Resolves with the next event of `type` in a conversation, skipping the snapshot. */
export function nextEvent<T extends ConversationEvent["type"]>(
	engine: Engine,
	id: ConversationId,
	type: T,
): Promise<Extract<ConversationEvent, { type: T }>> {
	return new Promise((resolve, reject) => {
		const stop = engine.subscribe(id, (event) => {
			if (event.type !== type) {
				return;
			}
			stop?.();
			resolve(event as Extract<ConversationEvent, { type: T }>);
		});
		if (!stop) {
			reject(new Error(`no conversation ${id}`));
		}
	});
}

/** The value a test needs to go on, or a failure saying it was missing; a test's stand in for `!`. */
export function defined<T>(value: T | null | undefined): T {
	if (value === undefined || value === null) {
		throw new Error(`expected a value, got ${value}`);
	}
	return value;
}
