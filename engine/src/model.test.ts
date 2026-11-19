import { describe, expect, test } from "bun:test";
import type {
	Api,
	AssistantMessageEvent,
	Model,
	Models,
} from "@earendil-works/pi-ai";
import { fauxAssistantMessage } from "@earendil-works/pi-ai/providers/faux";
import { piTutorModel } from "./model.ts";

interface Streamed {
	readonly model: Model<Api>;
	readonly context: { readonly messages: readonly { role: string }[] };
	readonly options: Record<string, unknown>;
}

/** A model collection that records each call and streams one finished reply. */
function recording() {
	const calls: Streamed[] = [];
	const models = {
		streamSimple(
			chosen: Model<Api>,
			context: Streamed["context"],
			options: Record<string, unknown>,
		) {
			calls.push({ model: chosen, context, options });
			return (async function* () {
				yield* [
					{
						type: "done",
						reason: "stop",
						message: fauxAssistantMessage("hi"),
					} as AssistantMessageEvent,
				];
			})();
		},
	} as unknown as Models;
	return { models, calls };
}

const model = (reasoning: boolean) =>
	({ id: "m", provider: "p", reasoning }) as unknown as Model<Api>;

async function drain(stream: AsyncIterable<AssistantMessageEvent>) {
	const events: AssistantMessageEvent[] = [];
	for await (const event of stream) {
		events.push(event);
	}
	return events;
}

describe("piTutorModel", () => {
	test("streams the collection's reply for its model, with the signal", async () => {
		const { models, calls } = recording();
		const { signal } = new AbortController();
		const chosen = model(false);
		const events = await drain(
			piTutorModel(models, chosen)(
				{
					systemPrompt: "be kind",
					messages: [{ role: "user", content: "hallo 👋", timestamp: 1 }],
				},
				signal,
			),
		);
		expect(events.map((e) => e.type)).toEqual(["done"]);
		expect(calls).toHaveLength(1);
		expect(calls[0]?.model).toBe(chosen);
		expect(calls[0]?.options).toEqual({ signal });
		// The system prompt travels as the transcript's leading system message.
		expect(calls[0]?.context.messages.map((m) => m.role)).toEqual([
			"system",
			"user",
		]);
	});

	test("asks for reasoning only from a model that can reason", async () => {
		const { models, calls } = recording();
		const { signal } = new AbortController();
		const context = { messages: [] };
		await drain(piTutorModel(models, model(true), "high")(context, signal));
		await drain(piTutorModel(models, model(false), "high")(context, signal));
		await drain(piTutorModel(models, model(true))(context, signal));
		expect(calls.map((c) => c.options)).toEqual([
			{ signal, reasoning: "high" },
			{ signal },
			{ signal },
		]);
	});
});
