import type { Tool } from "@earendil-works/pi-ai";
import type { HeardAnswer, HeardSum } from "@flawlezz/protocol";
import type { Ask } from "./asks.ts";
import Type, { type Static } from "typebox";
import { Compile } from "typebox/compile";
import { eager, toolArguments } from "./eager.ts";
import type { TutorModel } from "./model.ts";
import { digitize, type EagerSums } from "./sums.ts";

/**
 * Filling in the open question card while the learner talks. A background model keeps the
 * live draft; the app itself hears "lock it in", because a model jumps on half a phrase the
 * recognizer has not finished (measured in the answer listener spike; numbers in docs/drive/voice-acts/record.yaml).
 */

/**
 * The learner telling the app to lock the answer in: a lock phrase that ends what they said so
 * far, in full. A phrase the recognizer cut off ("that's 240, lock"), one inside a sentence that
 * goes on, one they negate ("don't lock it") and one they ask about ("should I submit it") is
 * not one.
 */
const lockPhrase =
	/\b(lock (it |that )?in|lock (it|that)|look (it|that) in|that'?s my (final )?answer|submit( it)?|zet (hem|het) (maar )?vast|vastzetten|dat is mijn antwoord|indienen)[.!]?\s*$|(^|[,.!;]\s*)(go|klaar|final answer)[.!]?\s*$/i;
const endingLock = new RegExp(lockPhrase.source, "i");
const clauseBreak = /[,.!?;]\s*(?=\S)/;
const trailingBreak = /[,;:]$/;
const negated = /\b(don'?t|do not|not|never|no|niet|nog niet|geen)\b/i;
const asksBack =
	/^\s*(should|shall|can|could|do|does|is|are|will|would|may|moet|kan|zal|mag)\b/i;

const AnswerArgs = Type.Object({
	draft: Type.String({
		description:
			'The learner\'s answer as they mean it, or "" until they gave one.',
	}),
	from: Type.String({
		description:
			'The words of the transcript the draft comes from, copied exactly, or "".',
	}),
	dontKnow: Type.Optional(
		Type.Boolean({
			description:
				"True only when the learner gives up on this question without an answer.",
		}),
	),
});
const checkAnswerArgs = Compile(AnswerArgs);

type AnswerReply = Static<typeof AnswerArgs>;

const showAnswerTool: Tool = {
	name: "show_answer",
	description: "Shows the answer draft the question card should hold now.",
	parameters: AnswerArgs,
};

async function call(
	model: TutorModel,
	prompt: string,
	signal: AbortSignal,
): Promise<AnswerReply | undefined> {
	const args = await toolArguments(
		model,
		answerSystemPrompt,
		prompt,
		showAnswerTool,
		signal,
	);
	return checkAnswerArgs.Check(args) ? args : undefined;
}

export function saysLock(words: string): boolean {
	if (!lockPhrase.test(words)) {
		return false;
	}
	// The last clause is the one that says it; it must neither negate nor ask.
	const clause = words.split(clauseBreak).at(-1) ?? words;
	return !(negated.test(clause) || asksBack.test(clause));
}

/** `words` without the lock phrases that end them ("it stays at 300. Lock it in. Lock it in."). */
export function withoutLock(words: string): string {
	let rest = words.trim();
	while (saysLock(rest)) {
		const shorter = rest
			.replace(endingLock, "")
			.trim()
			.replace(trailingBreak, "");
		if (shorter === rest) {
			break;
		}
		rest = shorter;
	}
	return rest;
}

export const answerSystemPrompt = `You keep the answer draft on a question card while a learner answers it out loud.
The transcript comes from speech recognition: it may contain fillers, stutters, self corrections, recognition errors, and it may stop mid sentence.

Call show_answer with the draft and where it came from, as they should be right now.
- draft: the learner's current answer to the question, as they mean it. Update it as soon as they say an answer; do not wait for them to finish. Leave it "" until they give one. Thinking aloud, weighing options without choosing, working steps, and questions back are not an answer.
- A tentative answer counts once they offer it as theirs ("I'd say about 150", "maybe 150 then").
- The app works out sums the learner says and lists them with their results. When their answer is, or uses, one of those results ("so that's the answer", "times three of that", "the first one"), put the result in the draft; they should not have to say it again.
- Self corrections replace: "100, no wait, 150" gives 150. A later answer replaces an earlier one. Reasons given after the answer do not change it.
- Answer kind number: digits, with the unit when they say one ("six thousand" is "6000", "honderd megabit" is "100 Mb/s"). text: a short phrase in their words. long: their whole answer as one to three clean sentences, only what they said, adding nothing; start as soon as they begin and let it grow.
- Keep the learner's language.
- Words that tell the app to lock or submit the answer ("lock it in", "that's my answer", "go") are not part of the draft.
- dontKnow: true only when the learner gives up on this question without giving an answer ("I don't know", "no idea", "geen idee", "I have no clue, I can't remember it"); draft is then "". It is not "I don't know" when they still think it through ("I don't know... maybe 150" gives draft 150), when they don't know something else yet still answer ("I have no idea what SDN means, but I'd guess a central controller" gives that draft), or when they hedge an answer ("not sure, but 150"). An answer after it replaces it. Leave dontKnow out otherwise.
- from: the stretch of the transcript the draft comes from, copied exactly, character for character, as one piece. For a correction, the corrected words. "" when draft is "".`;

export function answerPrompt(
	words: string,
	ask: Ask,
	draft: string | undefined,
	sums: readonly HeardSum[] = [],
): string {
	const worked = sums
		.map(
			(sum) =>
				`- ${sum.label ? `${sum.label}: ` : ""}${sum.expression} = ${sum.value}`,
		)
		.join("\n");
	return `Transcript (most recent speech, may end mid sentence):\n"${words}"\n\n${worked ? `Sums the app worked out from it:\n${worked}\n\n` : ""}Open question card (answer kind ${ask.kind}):\n"${ask.question}"\n\nCurrent draft: ${draft ? `"${draft}"` : "(empty)"}`;
}

export interface EagerAnswer {
	readonly answer: HeardAnswer;
	readonly hear: (words: string) => void;
	/** The worked out sums changed: the draft is made again, so it can use a new result. */
	readonly sumsChanged: () => void;
	/**
	 * Resolves once the draft is up to date with the newest words and the sums worked out from
	 * them: the sums settle first, since new sums ask for the draft again (`sumsChanged`).
	 */
	readonly settled: () => Promise<void>;
	readonly stop: () => void;
}

/**
 * One spoken turn's draft for `ask`: the lock is heard at once, the draft follows the model.
 * The model reads the words with the sums worked out from them (`sums`, the turn's), so a result
 * can go into the draft without the learner saying it again.
 */
export function eagerAnswer({
	ask,
	draft,
	models,
	sums,
	onChange,
	timeout,
}: {
	ask: Ask;
	draft?: string | undefined;
	models: () => readonly TutorModel[];
	sums: Pick<EagerSums, "listening" | "settled">;
	onChange: () => void;
	timeout?: number;
}): EagerAnswer {
	let answer: HeardAnswer = { ask: ask.id, ...(draft ? { draft } : {}) };
	let heard = "";
	// What the model is asked about: the words and the sums, so new sums alone ask again.
	const input = (words: string) =>
		JSON.stringify({ words, sums: sums.listening.sums });
	const asking = eager<AnswerReply>({
		models,
		timeout,
		ask: (model, asked, signal) => {
			const { words, sums: worked } = JSON.parse(asked) as {
				words: string;
				sums: HeardSum[];
			};
			return call(
				model,
				answerPrompt(words, ask, answer.draft, worked),
				signal,
			);
		},
		onReply(asked, reply) {
			if (!reply) {
				return;
			}
			const { words } = JSON.parse(asked) as { words: string };
			const heardDraft =
				ask.kind === "number"
					? digitize(reply.draft.trim())
					: reply.draft.trim();
			// Once an answer was heard this turn it stays heard, even when a later reply leaves out where it came from.
			const from =
				reply.from && words.includes(reply.from) ? reply.from : answer.from;
			answer = heardDraft
				? {
						ask: ask.id,
						draft: heardDraft,
						...(from === undefined ? {} : { from }),
					}
				: { ask: ask.id, ...(reply.dontKnow ? { dontKnow: true } : {}) };
			onChange();
		},
	});
	return {
		get answer() {
			return answer;
		},
		hear(words) {
			heard = words;
			asking.hear(input(words));
		},
		sumsChanged() {
			if (heard.trim()) {
				asking.hear(input(heard));
			}
		},
		async settled() {
			await sums.settled();
			await asking.settled();
		},
		stop: () => asking.stop(),
	};
}
