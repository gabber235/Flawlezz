import type { Api, AssistantMessageEvent, Context, Model, Models, ThinkingLevel } from "@earendil-works/pi-ai";
import { builtinModels } from "@earendil-works/pi-ai/providers/all";

export type { AssistantMessage, Context, Message, Tool, ToolCall, ToolResultMessage } from "@earendil-works/pi-ai";

/**
 * The only way the app talks to a language model. Implementations stream one reply;
 * they report failures as events and must honour the signal.
 */
export type TutorModel = (context: Context, signal: AbortSignal) => AsyncIterable<AssistantMessageEvent>;

export function createTutorModel(models: Models, model: Model<Api>, reasoning: ThinkingLevel): TutorModel {
  return (context, signal) => models.streamSimple(model, context, { reasoning: model.reasoning ? reasoning : undefined, signal });
}

/**
 * Builds the model named by a "provider/model-id" setting, for example
 * "openrouter/anthropic/claude-opus-5.5". Credentials come from the provider's environment variable.
 */
export function tutorModelFromSetting(setting: string, reasoning: ThinkingLevel): TutorModel {
  const slash = setting.indexOf("/");
  if (slash < 1) throw new Error(`model setting "${setting}" is not provider/model-id`);
  const models = builtinModels();
  const [provider, id] = [setting.slice(0, slash), setting.slice(slash + 1)];
  const model = models.getModel(provider, id);
  if (!model) throw new Error(`unknown model "${id}" for provider "${provider}"`);
  return createTutorModel(models, model, reasoning);
}
