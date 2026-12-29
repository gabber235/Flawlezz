// The tutor's model for a lesson, on the learner's own key. Each provider has one default,
// all in the price tier of Claude Sonnet 5.5; choosing another model is for later.
import { createAnthropic } from "@ai-sdk/anthropic";
import { createGoogleGenerativeAI } from "@ai-sdk/google";
import { createOpenAI } from "@ai-sdk/openai";
import type { EmbeddingModelV4, LanguageModelV4 } from "@ai-sdk/provider";
import { createOpenRouter } from "@openrouter/ai-sdk-provider";
import type { ToolSet } from "ai";
import type { Provider } from "./schema.ts";

export const defaultModels = {
	anthropic: "claude-sonnet-5-5",
	openai: "gpt-6.2-sol",
	google: "gemini-4-neon",
	openrouter: "anthropic/claude-sonnet-5.5",
} as const satisfies Record<Provider, string>;

export function tutorModel(
	provider: Provider,
	apiKey: string,
	id: string = defaultModels[provider],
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
 * The hosted trial's model, on our OpenRouter key (HOSTED_OPENROUTER_API_KEY). The evals pick
 * it; it starts on Claude Sonnet 5.5.
 */
export const trialModelId = "anthropic/claude-sonnet-5.5";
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
