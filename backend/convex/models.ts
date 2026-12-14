// The tutor's model for a lesson, on the learner's own key. Each provider has one default,
// all in the price tier of Claude Sonnet 5.5; choosing another model is for later.
import { createAnthropic } from "@ai-sdk/anthropic";
import { createGoogleGenerativeAI } from "@ai-sdk/google";
import { createOpenAI } from "@ai-sdk/openai";
import type { LanguageModelV4 } from "@ai-sdk/provider";
import { createOpenRouter } from "@openrouter/ai-sdk-provider";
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
): LanguageModelV4 {
	const id = defaultModels[provider];
	switch (provider) {
		case "anthropic":
			return createAnthropic({ apiKey })(id);
		case "openai":
			return createOpenAI({ apiKey })(id);
		case "google":
			return createGoogleGenerativeAI({ apiKey })(id);
		case "openrouter":
			return createOpenRouter({ apiKey })(id);
	}
}
