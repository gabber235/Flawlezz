import { afterEach, describe, expect, jest, test } from "bun:test";
import type { AssistantMessageEvent } from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import type { Context, TutorModel } from "./model.ts";
import { tidySystemPrompt, tidyWords } from "./tidy.ts";

/** A model that answers with `content` once, recording what it was asked. */
function answering(
	content: Parameters<typeof fauxAssistantMessage>[0],
	asked: Context[] = [],
): TutorModel {
	return async function* (context) {
		asked.push(context);
		yield* [
			{
				type: "done",
				reason: "stop",
				message: fauxAssistantMessage(content),
			} as AssistantMessageEvent,
		];
	};
}

const tidied = (text: string | number) =>
	answering([fauxToolCall("show_tidied", { text })]);

/** A model that waits until it is cancelled, then reports the cancel as models do. */
const hanging: TutorModel = async function* (_context, signal) {
	await new Promise((resolve) =>
		signal.addEventListener("abort", resolve, { once: true }),
	);
	yield {
		type: "error",
		reason: "aborted",
		error: fauxAssistantMessage(""),
	} as AssistantMessageEvent;
};

afterEach(() => {
	jest.useRealTimers();
});

describe("tidyWords", () => {
	test("returns the first model's tidied words, trimmed", async () => {
		const asked: Context[] = [];
		const model = answering(
			[fauxToolCall("show_tidied", { text: "  27 times 4.\n" })],
			asked,
		);
		expect(await tidyWords([model], 'um 27 times 3, no "wait", times 4')).toBe(
			"27 times 4.",
		);
		expect(asked).toHaveLength(1);
		expect(asked[0]?.systemPrompt).toBe(tidySystemPrompt);
		expect(asked[0]?.tools?.map((t) => t.name)).toEqual(["show_tidied"]);
		expect(asked[0]?.messages[0]?.content).toBe(
			'Spoken words:\n"um 27 times 3, no "wait", times 4"',
		);
	});

	test("keeps unicode words as the model wrote them", async () => {
		expect(await tidyWords([tidied("Waarom is één 1? 日本語 🙂")], "eh")).toBe(
			"Waarom is één 1? 日本語 🙂",
		);
	});

	test("takes JSON from a model that answered in words", async () => {
		const model = answering([fauxText('Here: {"text": "Hello there."}')]);
		expect(await tidyWords([model], "uh hello there")).toBe("Hello there.");
	});

	test("an unusable answer falls through to the next model", async () => {
		const unusable = [
			tidied(""),
			tidied("   "),
			tidied(42),
			answering([fauxToolCall("show_tidied", {})]),
			answering([fauxText("no idea")]),
		];
		for (const model of unusable) {
			// biome-ignore lint/performance/noAwaitInLoops: one model after another keeps failures readable.
			expect(await tidyWords([model, tidied("fixed")], "x")).toBe("fixed");
		}
	});

	test("a model that throws or reports an error falls through to the next", async () => {
		// Fails on the first read, before it streams anything.
		const throwing: TutorModel = () => ({
			[Symbol.asyncIterator]: () => ({
				next: () => Promise.reject(new Error("socket closed")),
			}),
		});
		const failing: TutorModel = async function* () {
			yield* [
				{
					type: "error",
					reason: "error",
					error: fauxAssistantMessage("rate limited"),
				} as AssistantMessageEvent,
			];
		};
		expect(await tidyWords([throwing, failing, tidied("third")], "x")).toBe(
			"third",
		);
	});

	test("undefined when every model fails, or there are none", async () => {
		expect(await tidyWords([tidied(""), tidied(1)], "x")).toBe(undefined);
		expect(await tidyWords([], "x")).toBe(undefined);
	});

	test("a model that takes too long is cancelled and the next one is asked", async () => {
		jest.useFakeTimers();
		let done = false;
		const result = tidyWords([hanging, tidied("in time")], "x", 500).then(
			(text) => {
				done = true;
				return text;
			},
		);
		await Promise.resolve();
		jest.advanceTimersByTime(499);
		await Promise.resolve();
		expect(done).toBe(false);
		jest.advanceTimersByTime(1);
		expect(await result).toBe("in time");
	});

	test("only slow models is undefined once each has had its time", async () => {
		jest.useFakeTimers();
		const result = tidyWords([hanging, hanging], "x", 100);
		for (let i = 0; i < 2; i++) {
			// Let the next model start before its timer is run.
			for (let j = 0; j < 10; j++) {
				// biome-ignore lint/performance/noAwaitInLoops: each turn lets one more continuation run.
				await Promise.resolve();
			}
			jest.advanceTimersByTime(100);
		}
		expect(await result).toBe(undefined);
	});
});
