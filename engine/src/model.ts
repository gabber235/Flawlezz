import type {
	Api,
	AssistantMessageEvent,
	Context,
	Model,
	Models,
	ThinkingLevel,
} from "@earendil-works/pi-ai";
import { normalizeContext } from "@earendil-works/pi-ai/utils/transcript";

export type {
	AssistantMessage,
	Context,
	Message,
	ToolCall,
} from "@earendil-works/pi-ai";

/**
 * The only way the engine talks to a language model. An implementation streams one reply,
 * reports failures as `error` events rather than throwing, and must honour `signal`.
 */
export type TutorModel = (
	context: Context,
	signal: AbortSignal,
) => AsyncIterable<AssistantMessageEvent>;

/** A `TutorModel` backed by a pi-ai model collection. */
export function piTutorModel(
	models: Models,
	model: Model<Api>,
	reasoning?: ThinkingLevel,
): TutorModel {
	return (context, signal) =>
		models.streamSimple(model, normalizeContext(context), {
			signal,
			...(model.reasoning && reasoning ? { reasoning } : {}),
		});
}
