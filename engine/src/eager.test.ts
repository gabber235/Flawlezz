import { afterEach, describe, expect, jest, test } from "bun:test";
import type { AssistantMessageEvent, Tool } from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import Type from "typebox";
import { eager, toolArguments } from "./eager.ts";
import type { Context, TutorModel } from "./model.ts";

/** A stand in for a model: eager only passes it to `ask`, so its identity is all that matters. */
const named = (name: string): TutorModel => {
	const model: TutorModel = async function* () {
		// Never streams; eager hands models to `ask` without calling them.
	};
	Object.defineProperty(model, "name", { value: name });
	return model;
};

interface Call {
	readonly model: string;
	readonly words: string;
	readonly signal: AbortSignal;
	readonly answer: (reply: string | undefined) => void;
	readonly fail: (error: unknown) => void;
}

/** An eager whose calls wait until the test answers them, and whose replies are recorded. */
function scripted(
	modelNames: readonly string[] | (() => readonly string[]),
	timeout?: number,
) {
	const calls: Call[] = [];
	const replies: [string, string | undefined][] = [];
	const list = typeof modelNames === "function" ? modelNames : () => modelNames;
	const models = new Map<string, TutorModel>();
	const modelFor = (name: string) => {
		const known = models.get(name) ?? named(name);
		models.set(name, known);
		return known;
	};
	const asker = eager<string>({
		models: () => list().map(modelFor),
		ask: (model, words, signal) =>
			new Promise((resolve, reject) => {
				calls.push({
					model: model.name,
					words,
					signal,
					answer: resolve,
					fail: reject,
				});
			}),
		onReply: (words, reply) => {
			replies.push([words, reply]);
		},
		timeout,
	});
	/** The newest call, after letting eager run up to its next `ask`. */
	const last = async () => {
		await flush();
		const call = calls.at(-1);
		if (!call) {
			throw new Error("no call was made");
		}
		return call;
	};
	return { asker, calls, replies, last };
}

/** Lets every pending promise continuation run. */
async function flush() {
	for (let i = 0; i < 20; i++) {
		// biome-ignore lint/performance/noAwaitInLoops: each turn lets one more continuation run.
		await Promise.resolve();
	}
}

afterEach(() => {
	jest.useRealTimers();
});

describe("eager", () => {
	test("asks the first model about the words at once and takes its reply", async () => {
		const { asker, calls, replies, last } = scripted(["fast", "slow"]);
		asker.hear("two plus two");
		expect(calls.map((c) => [c.model, c.words])).toEqual([
			["fast", "two plus two"],
		]);
		(await last()).answer("4");
		await asker.settled();
		expect(replies).toEqual([["two plus two", "4"]]);
	});

	test("keeps one call in flight and skips to the newest words", async () => {
		const { asker, calls, replies, last } = scripted(["fast"]);
		asker.hear("two");
		asker.hear("two plus");
		asker.hear("two plus three");
		expect(calls).toHaveLength(1);
		(await last()).answer("2");
		(await last()).answer("5");
		await asker.settled();
		expect(calls.map((c) => c.words)).toEqual(["two", "two plus three"]);
		expect(replies).toEqual([
			["two", "2"],
			["two plus three", "5"],
		]);
	});

	test("asks nothing again for words already answered or in flight", async () => {
		const { asker, calls, replies, last } = scripted(["fast"]);
		asker.hear("hello");
		asker.hear("hello");
		(await last()).answer("hi");
		await asker.settled();
		asker.hear("hello");
		await asker.settled();
		expect(calls).toHaveLength(1);
		expect(replies).toEqual([["hello", "hi"]]);
	});

	test("asks nothing about blank words", async () => {
		const { asker, calls, replies } = scripted(["fast"]);
		asker.hear("");
		asker.hear("  \n\t");
		await asker.settled();
		expect(calls).toEqual([]);
		expect(replies).toEqual([]);
	});

	test("asks about words that come back after other words were answered", async () => {
		const { asker, calls, last } = scripted(["fast"]);
		asker.hear("one");
		(await last()).answer("1");
		await asker.settled();
		asker.hear("one two");
		(await last()).answer("12");
		await asker.settled();
		asker.hear("one");
		(await last()).answer("1 again");
		await asker.settled();
		expect(calls.map((c) => c.words)).toEqual(["one", "one two", "one"]);
	});

	test("a failing model hands over to the next for the rest of the turn", async () => {
		const { asker, calls, replies, last } = scripted(["a", "b", "c"]);
		asker.hear("first");
		(await last()).fail(new Error("rate limited"));
		(await last()).answer(undefined);
		(await last()).answer("from c");
		await asker.settled();
		asker.hear("second");
		(await last()).answer("c again");
		await asker.settled();
		expect(calls.map((c) => [c.model, c.words])).toEqual([
			["a", "first"],
			["b", "first"],
			["c", "first"],
			["c", "second"],
		]);
		expect(replies).toEqual([
			["first", "from c"],
			["second", "c again"],
		]);
	});

	test("when every model fails the reply is undefined and the last model is tried next", async () => {
		const { asker, calls, replies, last } = scripted(["a", "b"]);
		asker.hear("first");
		(await last()).answer(undefined);
		(await last()).fail("network down");
		await asker.settled();
		asker.hear("second");
		(await last()).answer("b recovered");
		await asker.settled();
		expect(calls.map((c) => [c.model, c.words])).toEqual([
			["a", "first"],
			["b", "first"],
			["b", "second"],
		]);
		expect(replies).toEqual([
			["first", undefined],
			["second", "b recovered"],
		]);
	});

	test("no models at all is a failed reply, not a hang", async () => {
		const { asker, calls, replies } = scripted([]);
		asker.hear("anything");
		await asker.settled();
		expect(calls).toEqual([]);
		expect(replies).toEqual([["anything", undefined]]);
	});

	test("still asks a model when the list shrinks below the one preferred", async () => {
		let names = ["a", "b", "c"];
		const { asker, calls, replies, last } = scripted(() => names);
		asker.hear("first");
		(await last()).answer(undefined);
		(await last()).answer(undefined);
		(await last()).answer("c");
		await asker.settled();
		names = ["a"];
		asker.hear("second");
		(await last()).answer("a again");
		await asker.settled();
		expect(calls.map((c) => [c.model, c.words]).at(-1)).toEqual([
			"a",
			"second",
		]);
		expect(replies.at(-1)).toEqual(["second", "a again"]);
	});

	test("a model that takes too long is cancelled and the next one is asked", async () => {
		jest.useFakeTimers();
		const { asker, calls, replies, last } = scripted(["slow", "fast"], 1000);
		asker.hear("words");
		const slow = await last();
		slow.signal.addEventListener("abort", () => slow.answer(undefined));
		jest.advanceTimersByTime(999);
		expect(slow.signal.aborted).toBe(false);
		jest.advanceTimersByTime(1);
		expect(slow.signal.aborted).toBe(true);
		const fast = await last();
		expect(fast.model).toBe("fast");
		fast.answer("done");
		await asker.settled();
		expect(replies).toEqual([["words", "done"]]);
		expect(calls).toHaveLength(2);
	});

	test("a reply in time clears its timer, so a later call is not cut short", async () => {
		jest.useFakeTimers();
		const { asker, last } = scripted(["only"], 1000);
		asker.hear("one");
		jest.advanceTimersByTime(900);
		(await last()).answer("1");
		await asker.settled();
		asker.hear("one two");
		const second = await last();
		jest.advanceTimersByTime(900);
		expect(second.signal.aborted).toBe(false);
		jest.advanceTimersByTime(100);
		expect(second.signal.aborted).toBe(true);
	});

	test("stop cancels the call in flight and takes no reply", async () => {
		const { asker, calls, replies, last } = scripted(["a", "b"]);
		asker.hear("words");
		const call = await last();
		asker.stop();
		expect(call.signal.aborted).toBe(true);
		call.answer(undefined);
		await asker.settled();
		expect(calls).toHaveLength(1);
		expect(replies).toEqual([]);
	});

	test("a reply that arrives after stop is dropped", async () => {
		const { asker, replies, last } = scripted(["a"]);
		asker.hear("words");
		const call = await last();
		asker.stop();
		call.answer("too late");
		await asker.settled();
		expect(replies).toEqual([]);
	});

	test("words heard after stop are ignored", async () => {
		const { asker, calls, replies } = scripted(["a"]);
		asker.stop();
		asker.hear("words");
		await asker.settled();
		expect(calls).toEqual([]);
		expect(replies).toEqual([]);
	});

	test("stop before any words and twice in a row is harmless", async () => {
		const { asker } = scripted(["a"]);
		asker.stop();
		asker.stop();
		await asker.settled();
	});

	test("settled waits for the newest words, including those heard during a call", async () => {
		const { asker, replies, last } = scripted(["a"]);
		asker.hear("one");
		let settled = false;
		const waiting = asker.settled().then(() => {
			settled = true;
		});
		asker.hear("one two");
		(await last()).answer("1");
		await flush();
		expect(settled).toBe(false);
		(await last()).answer("12");
		await waiting;
		expect(replies.map(([words]) => words)).toEqual(["one", "one two"]);
	});

	test("words heard while a reply is being taken are asked about next", async () => {
		const calls: string[] = [];
		const replies: string[] = [];
		const asker = eager<string>({
			models: () => [named("a")],
			ask: (_model, words) => {
				calls.push(words);
				return Promise.resolve(words.toUpperCase());
			},
			onReply: (words, reply) => {
				replies.push(`${words}:${reply}`);
				if (words === "one") {
					asker.hear("one two");
				}
			},
		});
		asker.hear("one");
		await asker.settled();
		expect(calls).toEqual(["one", "one two"]);
		expect(replies).toEqual(["one:ONE", "one two:ONE TWO"]);
	});

	test("words heard just as a run ends still get asked", async () => {
		const calls: string[] = [];
		const asker = eager<string>({
			models: () => [named("a")],
			ask: (_model, words) => {
				calls.push(words);
				return Promise.resolve("ok");
			},
			onReply: (words) => {
				if (words === "one") {
					// After the run's loop has checked the words, before its end is handled.
					queueMicrotask(() => asker.hear("one two"));
				}
			},
		});
		asker.hear("one");
		await asker.settled();
		await flush();
		await asker.settled();
		expect(calls).toEqual(["one", "one two"]);
	});
});

const tool: Tool = {
	name: "show",
	description: "Shows a value.",
	parameters: Type.Object({ text: Type.String() }),
};

/** A model that streams `events` and records what it was shown. */
function streaming(events: readonly AssistantMessageEvent[]) {
	const seen: { context: Context; signal: AbortSignal }[] = [];
	const model: TutorModel = async function* (context, signal) {
		seen.push({ context, signal });
		yield* events;
	};
	return { model, seen };
}

const done = (message: ReturnType<typeof fauxAssistantMessage>) =>
	({
		type: "done",
		reason: "stop",
		message,
	}) as AssistantMessageEvent;

describe("toolArguments", () => {
	const { signal } = new AbortController();

	test("returns the arguments of the call to the tool and passes the prompt and signal", async () => {
		const { model, seen } = streaming([
			done(fauxAssistantMessage([fauxToolCall("show", { text: "héllo 👋" })])),
		]);
		expect(
			await toolArguments(model, "system", "the prompt", tool, signal),
		).toEqual({ text: "héllo 👋" });
		expect(seen).toHaveLength(1);
		expect(seen[0]?.context.systemPrompt).toBe("system");
		expect(seen[0]?.context.tools).toEqual([tool]);
		expect(seen[0]?.context.messages.map((m) => m.content)).toEqual([
			"the prompt",
		]);
		expect(seen[0]?.signal).toBe(signal);
	});

	test("ignores calls to other tools and reads JSON from the text instead", async () => {
		const { model } = streaming([
			done(
				fauxAssistantMessage([
					fauxToolCall("other", { text: "wrong" }),
					fauxText('Sure! {"text": "from words"} there you go'),
				]),
			),
		]);
		expect(await toolArguments(model, "s", "p", tool, signal)).toEqual({
			text: "from words",
		});
	});

	test("joins text parts before reading the JSON", async () => {
		const { model } = streaming([
			done(fauxAssistantMessage([fauxText('{"text": '), fauxText('"split"}')])),
		]);
		expect(await toolArguments(model, "s", "p", tool, signal)).toEqual({
			text: "split",
		});
	});

	test("text without a JSON object is undefined", async () => {
		for (const text of ["no braces here", "} backwards {", "{not json}", ""]) {
			const { model } = streaming([done(fauxAssistantMessage(text))]);
			// biome-ignore lint/performance/noAwaitInLoops: one case after another keeps failures readable.
			expect(await toolArguments(model, "s", "p", tool, signal)).toBe(
				undefined,
			);
		}
	});

	test("an error event is undefined, even after a done", async () => {
		const failed = fauxAssistantMessage("partial");
		const { model } = streaming([
			done(fauxAssistantMessage([fauxToolCall("show", { text: "x" })])),
			{ type: "error", reason: "error", error: failed },
		]);
		expect(await toolArguments(model, "s", "p", tool, signal)).toBe(undefined);
	});

	test("a stream that ends without a reply is undefined", async () => {
		const { model } = streaming([]);
		expect(await toolArguments(model, "s", "p", tool, signal)).toBe(undefined);
	});
});
