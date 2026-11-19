import type { Tool, ToolCall } from "@earendil-works/pi-ai";
import type { AssistantMessage, TutorModel } from "./model.ts";

/**
 * Asks a background model about the newest words of a spoken turn: one call in flight, the
 * newest words next, so a slow model skips ahead instead of falling behind. A model that fails
 * or takes too long hands over to the next one for the rest of the turn.
 */
export interface Eager {
	/** The newest words; asked about as soon as no call is in flight. */
	readonly hear: (words: string) => void;
	/** Resolves once the newest words have been answered, or every model failed on them. */
	readonly settled: () => Promise<void>;
	/** Ends the turn: the call in flight is cancelled and no reply is taken any more. */
	readonly stop: () => void;
}

export interface EagerOptions<Reply> {
	/** Models to ask, best first. */
	readonly models: () => readonly TutorModel[];
	/** One call to one model about `words`; undefined when it fails or answers nothing usable. */
	readonly ask: (
		model: TutorModel,
		words: string,
		signal: AbortSignal,
	) => Promise<Reply | undefined>;
	/** Takes a reply for `words`; undefined when every model failed on them. */
	readonly onReply: (words: string, reply: Reply | undefined) => void;
	/** How long a model may take before the next one is tried, in milliseconds. */
	readonly timeout?: number | undefined;
}

export function eager<Reply>({
	models,
	ask,
	onReply,
	timeout = 4000,
}: EagerOptions<Reply>): Eager {
	let words = "";
	let answered = "";
	let asking: AbortController | undefined;
	let running: Promise<void> | undefined;
	let preferred = 0;
	let stopped = false;

	/** Asks the models about `asked`, from the preferred one on, until one replies. */
	async function askModels(asked: string): Promise<Reply | undefined> {
		const candidates = models();
		let reply: Reply | undefined;
		// The list can shrink during a turn (a provider signed out); the last model left stands in.
		for (
			let i = Math.max(0, Math.min(preferred, candidates.length - 1));
			i < candidates.length && !stopped && reply === undefined;
			i++
		) {
			const model = candidates[i];
			if (!model) {
				break;
			}
			asking = new AbortController();
			const timer = setTimeout(() => asking?.abort(), timeout);
			// biome-ignore lint/performance/noAwaitInLoops: a fallback: the next model is asked only when this one fails.
			reply = await ask(model, asked, asking.signal).catch(() => undefined);
			clearTimeout(timer);
			if (reply === undefined && !stopped) {
				preferred = Math.min(i + 1, candidates.length - 1);
			}
		}
		asking = undefined;
		return reply;
	}

	async function run(): Promise<void> {
		while (!stopped && words.trim() && words !== answered) {
			const asked = words;
			// biome-ignore lint/performance/noAwaitInLoops: one call in flight: the newest words are asked about once the last reply is in.
			const reply = await askModels(asked);
			if (stopped) {
				return;
			}
			answered = asked;
			onReply(asked, reply);
		}
	}

	const start = () => {
		running = run().finally(() => {
			running = undefined;
			// Words heard while the last reply was being taken are asked about now.
			if (!stopped && words.trim() && words !== answered) {
				start();
			}
		});
	};

	return {
		hear(heard) {
			if (stopped) {
				return;
			}
			words = heard;
			if (!running) {
				start();
			}
		},
		async settled() {
			while (running) {
				// biome-ignore lint/performance/noAwaitInLoops: a run can start another when it ends, so each is awaited in turn until none is left.
				await running;
			}
		},
		stop() {
			stopped = true;
			asking?.abort();
		},
	};
}

/**
 * One background call that should end in a call to `tool`: its arguments, or a JSON object in
 * the reply's text from a model that answered in words. Undefined when the call fails.
 */
export async function toolArguments(
	model: TutorModel,
	systemPrompt: string,
	prompt: string,
	tool: Tool,
	signal: AbortSignal,
): Promise<unknown> {
	let reply: AssistantMessage | undefined;
	for await (const event of model(
		{
			systemPrompt,
			messages: [{ role: "user", content: prompt, timestamp: Date.now() }],
			tools: [tool],
		},
		signal,
	)) {
		if (event.type === "done") {
			reply = event.message;
		}
		if (event.type === "error") {
			return undefined;
		}
	}
	if (!reply) {
		return undefined;
	}
	const call = reply.content.find(
		(part): part is ToolCall =>
			part.type === "toolCall" && part.name === tool.name,
	);
	if (call) {
		return call.arguments;
	}
	const text = reply.content
		.map((part) => (part.type === "text" ? part.text : ""))
		.join("");
	try {
		return JSON.parse(text.slice(text.indexOf("{"), text.lastIndexOf("}") + 1));
	} catch {
		return undefined;
	}
}
