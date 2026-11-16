import type { Tool } from "@earendil-works/pi-ai";
import Type from "typebox";
import { Compile } from "typebox/compile";
import { toolArguments } from "./eager.ts";
import type { TutorModel } from "./model.ts";

/**
 * Spoken words tidied for the learner's own bubble: fillers, stutters and false starts out,
 * light grammar fixes. Only the screen shows it; the tutor keeps the words as heard, because
 * hesitation tells it how sure the learner is.
 */

const TidyArgs = Type.Object({
	text: Type.String({ description: "The tidied words." }),
});
const checkTidyArgs = Compile(TidyArgs);
const showTidiedTool: Tool = {
	name: "show_tidied",
	description: "Shows the tidied words in the learner's chat bubble.",
	parameters: TidyArgs,
};

export const tidySystemPrompt = `You tidy what a learner said out loud, for their own chat bubble. The words come from speech recognition.
Call show_tidied with the tidied words.
- Remove fillers (um, uh, like, you know, eh, ehm), stutters, repeated words and false starts.
- A self correction keeps only the corrected version: "27 times 3, no wait, times 4" becomes "27 times 4".
- Fix grammar and punctuation lightly. Keep their words, their meaning, every number and unit, and their language.
- Never add anything, answer anything, or explain anything. Questions stay questions.`;

/** The words tidied, or undefined when every model failed or took longer than `timeout` milliseconds. */
export async function tidyWords(
	models: readonly TutorModel[],
	words: string,
	timeout = 8000,
): Promise<string | undefined> {
	for (const model of models) {
		const controller = new AbortController();
		const timer = setTimeout(() => controller.abort(), timeout);
		// biome-ignore lint/performance/noAwaitInLoops: a fallback: the next model is asked only when this one fails.
		const args = await toolArguments(
			model,
			tidySystemPrompt,
			`Spoken words:\n"${words}"`,
			showTidiedTool,
			controller.signal,
		).catch(() => undefined);
		clearTimeout(timer);
		if (checkTidyArgs.Check(args) && args.text.trim()) {
			return args.text.trim();
		}
	}
	return undefined;
}
