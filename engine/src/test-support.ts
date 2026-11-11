import { createModels, type AssistantMessage } from "@earendil-works/pi-ai";
import { fauxProvider, type RegisterFauxProviderOptions } from "@earendil-works/pi-ai/providers/faux";
import type { ConversationEvent, ConversationId } from "@flawlezz/protocol";
import type { Engine } from "./engine.ts";
import { piTutorModel, type TutorModel } from "./model.ts";

/** A context message reduced to what tests assert on. */
export interface SeenMessage {
  readonly role: string;
  readonly text: string;
}

/**
 * A real pi-ai model collection with the faux provider, replying with `responses` in order.
 * `contexts` records what the model was shown on each call.
 */
export function fauxTutorModel(responses: AssistantMessage[], options: RegisterFauxProviderOptions = {}): { model: TutorModel; contexts: SeenMessage[][] } {
  const faux = fauxProvider(options);
  const models = createModels();
  models.setProvider(faux.provider);
  faux.setResponses(responses);
  const inner = piTutorModel(models, faux.getModel());
  const contexts: SeenMessage[][] = [];
  const model: TutorModel = (context, signal) => {
    contexts.push(context.messages.map((m) => ({ role: m.role, text: textOf(m.content) })));
    return inner(context, signal);
  };
  return { model, contexts };
}

function textOf(content: unknown): string {
  if (typeof content === "string") return content;
  if (!Array.isArray(content)) return "";
  return content.map((part) => (part && typeof part === "object" && "text" in part ? String(part.text) : "")).join("");
}

/** Resolves with the next event of `type` in a conversation, skipping the snapshot. */
export function nextEvent<T extends ConversationEvent["type"]>(engine: Engine, id: ConversationId, type: T): Promise<Extract<ConversationEvent, { type: T }>> {
  return new Promise((resolve, reject) => {
    const stop = engine.subscribe(id, (event) => {
      if (event.type !== type) return;
      stop?.();
      resolve(event as Extract<ConversationEvent, { type: T }>);
    });
    if (!stop) reject(new Error(`no conversation ${id}`));
  });
}
