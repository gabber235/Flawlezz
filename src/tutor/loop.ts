import { validateToolArguments } from "@earendil-works/pi-ai";
import type { AssistantMessage, Message, Tool, ToolCall, ToolResultMessage, TutorModel } from "../model.ts";

/** What the learner may be told the tutor is doing. Deliberately says nothing about the content. */
export type Activity = "thinking" | "reading" | "remembering";

export type TutorTool = {
  definition: Tool;
  activity: Activity;
  run(args: unknown): Promise<string>;
};

export type TurnEvent =
  | { type: "busy"; activity: Activity }
  | { type: "text"; delta: string }
  | { type: "stored"; message: Message }
  | { type: "ended"; outcome: "finished" | "stopped" }
  | { type: "ended"; outcome: "failed"; reason: string };

const MAX_MODEL_CALLS = 40;

async function runTool(tools: TutorTool[], call: ToolCall): Promise<ToolResultMessage> {
  const respond = (text: string, isError: boolean): ToolResultMessage => ({
    role: "toolResult",
    toolCallId: call.id,
    toolName: call.name,
    content: [{ type: "text", text }],
    isError,
    timestamp: Date.now(),
  });
  try {
    const tool = tools.find((t) => t.definition.name === call.name);
    if (!tool) return respond(`unknown tool "${call.name}"`, true);
    return respond(await tool.run(validateToolArguments(tool.definition, call)), false);
  } catch (e) {
    return respond(e instanceof Error ? e.message : String(e), true);
  }
}

/**
 * Runs the tutor until it has answered the learner. Appends every finished message to `messages`
 * and reports it as "stored"; a reply that fails or is stopped midway is dropped. Stored messages are the
 * full transcript, thinking included, so they must stay on the hub; every other event is safe to show.
 */
export async function* runTurn(input: {
  model: TutorModel;
  systemPrompt: string;
  tools: TutorTool[];
  messages: Message[];
  signal: AbortSignal;
}): AsyncGenerator<TurnEvent> {
  const { model, systemPrompt, tools, messages, signal } = input;
  const context = { systemPrompt, messages, tools: tools.map((t) => t.definition) };

  for (let calls = 0; calls < MAX_MODEL_CALLS; calls++) {
    yield { type: "busy", activity: "thinking" };
    let reply: AssistantMessage | undefined;
    for await (const event of model(context, signal)) {
      if (event.type === "text_delta") yield { type: "text", delta: event.delta };
      else if (event.type === "done") reply = event.message;
      else if (event.type === "error") {
        if (event.reason === "aborted") yield { type: "ended", outcome: "stopped" };
        else yield { type: "ended", outcome: "failed", reason: event.error.errorMessage ?? "the model failed" };
        return;
      }
    }
    if (signal.aborted) return yield { type: "ended", outcome: "stopped" };
    if (!reply) return yield { type: "ended", outcome: "failed", reason: "the model ended without a reply" };
    if (reply.stopReason === "length") return yield { type: "ended", outcome: "failed", reason: "the reply got too long" };

    messages.push(reply);
    yield { type: "stored", message: reply };
    const calledTools = reply.content.filter((b): b is ToolCall => b.type === "toolCall");
    if (calledTools.length === 0) return yield { type: "ended", outcome: "finished" };

    for (const call of calledTools) {
      const activity = tools.find((t) => t.definition.name === call.name)?.activity;
      if (activity) yield { type: "busy", activity };
      const result = await runTool(tools, call);
      messages.push(result);
      yield { type: "stored", message: result };
    }
  }
  yield { type: "ended", outcome: "failed", reason: "the tutor kept working without answering" };
}
