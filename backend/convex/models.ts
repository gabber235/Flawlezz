// The tutor's model for a lesson, on the learner's own key. Each provider has one default,
// GPT 6.3 Astra where the key reaches it, because it hears the learner; choosing another model
// is for later.
import { createAnthropic } from "@ai-sdk/anthropic";
import { createGoogleGenerativeAI } from "@ai-sdk/google";
import { createOpenAI } from "@ai-sdk/openai";
import type { EmbeddingModelV4, LanguageModelV4 } from "@ai-sdk/provider";
import { convertUint8ArrayToBase64 } from "@ai-sdk/provider-utils";
import { createOpenRouter } from "@openrouter/ai-sdk-provider";
import type { ToolSet } from "ai";
import type { Provider } from "./schema.ts";

export const defaultModels = {
	anthropic: "claude-sonnet-5-5",
	openai: "gpt-6.3-astra",
	google: "gemini-4-neon",
	openrouter: "openai/gpt-6.3-astra",
} as const satisfies Record<Provider, string>;

/** The models that take sound, so the tutor hears what the learner said. */
const listeners: readonly string[] = [
	defaultModels.openai,
	defaultModels.openrouter,
];
export const hears = (id: string) => listeners.includes(id);

/** The model that answers in a conversation. The evals try another with TUTOR_MODEL. */
export const tutorModelId = (c: { provider: Provider; trial?: boolean }) =>
	c.trial ? trialModelId : process.env.TUTOR_MODEL || defaultModels[c.provider];

export function tutorModel(
	provider: Provider,
	apiKey: string,
	id: string,
): LanguageModelV4 {
	switch (provider) {
		case "anthropic":
			return createAnthropic({ apiKey })(id);
		case "openai":
			return createOpenAI({ apiKey })(id);
		case "google":
			return createGoogleGenerativeAI({ apiKey })(id);
		case "openrouter":
			return openRouterChat(apiKey, id);
	}
}

// OpenRouter reports each call's cost when asked; usage.ts records it.
const openRouterChat = (apiKey: string, id: string) =>
	createOpenRouter({ apiKey })(id, { usage: { include: true } });

/**
 * The hosted trial's model, on our OpenRouter key (HOSTED_OPENROUTER_API_KEY). It hears the
 * learner, like the default on a key of their own.
 */
export const trialModelId = defaultModels.openrouter;
export const trialModel = (apiKey: string): LanguageModelV4 =>
	openRouterChat(apiKey, trialModelId);

/**
 * Memory's helper models: a cheap judge that picks which recalled notes fit, and an embedding
 * model for meaning search. Anthropic has no embedding model, so its learners get word search
 * only.
 */
export const helperModels = {
	anthropic: { judge: "claude-haiku-5-5", embed: null },
	openai: { judge: "gpt-6.1-terra", embed: "text-embedding-3-small" },
	google: { judge: "gemini-3.8-flash", embed: "gemini-embedding-2" },
	openrouter: { judge: "anthropic/claude-haiku-5.5", embed: "baai/bge-m3" },
} as const satisfies Record<Provider, { judge: string; embed: string | null }>;

export function judgeModel(
	provider: Provider,
	apiKey: string,
): LanguageModelV4 {
	const id = helperModels[provider].judge;
	switch (provider) {
		case "anthropic":
			return createAnthropic({ apiKey })(id);
		case "openai":
			return createOpenAI({ apiKey })(id);
		case "google":
			return createGoogleGenerativeAI({ apiKey })(id);
		case "openrouter":
			return openRouterChat(apiKey, id);
	}
}

/** A model and the provider's own search tool, ready for one generateText call. */
export type WebSearcher = { model: LanguageModelV4; tools?: ToolSet };

/** The provider's cheap helper model with whole web search, limited to one search where it can be. */
export function webSearcher(provider: Provider, apiKey: string): WebSearcher {
	const id = helperModels[provider].judge;
	switch (provider) {
		case "anthropic": {
			const anthropic = createAnthropic({ apiKey });
			return {
				model: anthropic(id),
				tools: {
					web_search: anthropic.tools.webSearch_20250305({ maxUses: 1 }),
				},
			};
		}
		case "openai": {
			const openai = createOpenAI({ apiKey });
			return {
				model: openai(id),
				tools: {
					web_search: openai.tools.webSearch({ searchContextSize: "low" }),
				},
			};
		}
		case "google": {
			const google = createGoogleGenerativeAI({ apiKey });
			return {
				model: google(id),
				tools: { google_search: google.tools.googleSearch({}) },
			};
		}
		case "openrouter":
			// The plugin searches exactly once per call, and Exa returns the text it found.
			return {
				model: createOpenRouter({ apiKey })(id, {
					usage: { include: true },
					plugins: [{ id: "web", engine: "exa", max_results: 5 }],
				}),
			};
	}
}

/** The embedding model and its id, or null for a provider without one. */
export function embedModel(
	provider: Provider,
	apiKey: string,
): { id: string; model: EmbeddingModelV4 } | null {
	switch (provider) {
		case "anthropic":
			return null;
		case "openai": {
			const id = helperModels.openai.embed;
			return { id, model: createOpenAI({ apiKey }).embeddingModel(id) };
		}
		case "google": {
			const id = helperModels.google.embed;
			return {
				id,
				model: createGoogleGenerativeAI({ apiKey }).embeddingModel(id),
			};
		}
		case "openrouter": {
			const id = helperModels.openrouter.embed;
			return {
				id,
				model: createOpenRouter({ apiKey }).textEmbeddingModel(id),
			};
		}
	}
}

type Heard = { text: string; model: string; costUsd?: number };
type Transcriber = (
	apiKey: string,
	wav: Uint8Array<ArrayBuffer>,
	signal: AbortSignal,
) => Promise<Heard>;

const answered = async (response: Response) => {
	if (!response.ok) {
		throw new Error(
			`${response.status}: ${(await response.text()).slice(0, 300)}`,
		);
	}
	return (await response.json()) as {
		text?: string;
		usage?: {
			cost?: number;
			cost_details?: { upstream_inference_cost?: number | null };
		};
	};
};

/**
 * Speech to text on a key that offers it, chosen for speed: words appear while someone talks.
 * Both recognize the language by themselves. Without an entry a learner types, or has a device
 * that recognizes speech itself.
 */
export const transcribers: Partial<Record<Provider, Transcriber>> = {
	openrouter: async (apiKey, wav, signal) => {
		// The family the Mac app runs on the device, so both hear the same words.
		const model = "nvidia/parakeet-tdt-0.6b-v3";
		const { text, usage } = await answered(
			await fetch("https://openrouter.ai/api/v1/audio/transcriptions", {
				method: "POST",
				signal,
				headers: {
					Authorization: `Bearer ${apiKey}`,
					"Content-Type": "application/json",
				},
				body: JSON.stringify({
					model,
					input_audio: {
						data: convertUint8ArrayToBase64(wav),
						format: "wav",
					},
				}),
			}),
		);
		return {
			text: text?.trim() ?? "",
			model,
			...(usage?.cost === undefined
				? {}
				: {
						costUsd:
							usage.cost + (usage.cost_details?.upstream_inference_cost ?? 0),
					}),
		};
	},
	openai: async (apiKey, wav, signal) => {
		const model = "gpt-transcribe";
		const body = new FormData();
		body.append("model", model);
		body.append("file", new Blob([wav], { type: "audio/wav" }), "speech.wav");
		const { text } = await answered(
			await fetch("https://api.openai.com/v1/audio/transcriptions", {
				method: "POST",
				signal,
				headers: { Authorization: `Bearer ${apiKey}` },
				body,
			}),
		);
		return { text: text?.trim() ?? "", model };
	},
};
