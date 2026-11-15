import type { Tool } from "@earendil-works/pi-ai";
import type { Conversation, HeardAnswer } from "@flawlezz/protocol";
import Type from "typebox";
import { Compile } from "typebox/compile";
import { eager, toolArguments } from "./eager.ts";
import type { TutorModel } from "./model.ts";
import { digitize } from "./sums.ts";

/**
 * Filling in the open question card while the learner talks. A background model keeps the
 * draft answer; the app itself hears "lock it in", because a model jumps on half a phrase the
 * recognizer has not finished (measured in the answer listener spike).
 */

/** A question the tutor asked with an ask block that the learner has not answered yet. */
export interface OpenAsk {
  readonly id: string;
  /** text (a short answer), number, or long (a few sentences). */
  readonly kind: string;
  readonly question: string;
}

const askBlock = /^ *(:{3,})ask\b[^\n{]*\{([^}\n]*)\}[^\n]*\n([\s\S]*?)\n *\1 *$/gm;

/** The newest question still waiting for its answer: the one the learner looks at. */
export function openAsk(conversation: Conversation): OpenAsk | undefined {
  const answered = new Set(conversation.messages.flatMap((m) => m.parts.flatMap((p) => (p.kind === "answer" ? [p.ask] : []))));
  for (const message of [...conversation.messages].reverse()) {
    if (message.role !== "tutor" || message.status !== "complete") continue;
    for (const part of message.parts) {
      if (part.kind !== "text") continue;
      for (const [, , attributes, body] of part.text.matchAll(askBlock)) {
        const id = attributes!.match(/#([\w-]+)/)?.[1];
        if (id && !answered.has(id)) return { id, kind: attributes!.match(/\banswer=(\w+)/)?.[1] ?? "text", question: body!.trim() };
      }
    }
  }
  return undefined;
}

/**
 * The learner telling the app to lock the answer in, said in full: a phrase the recognizer cut
 * off ("that's 240, lock") is not one yet, and neither is "go" inside a sentence.
 */
const lockPhrase =
  /\b(lock (it|that)( in)?|that'?s my (final )?answer|final answer|submit( it)?|zet (hem|het) (maar )?vast|vastzetten|dat is mijn antwoord|indienen)\b|(^|[,.!?]\s*)(go|klaar)[.!]?\s*$/i;

export function saysLock(words: string): boolean {
  return lockPhrase.test(words);
}

const AnswerArgs = Type.Object({
  draft: Type.String({ description: 'The learner\'s answer as they mean it, or "" until they gave one.' }),
  from: Type.String({ description: 'The words of the transcript the draft comes from, copied exactly, or "".' }),
});
const checkAnswerArgs = Compile(AnswerArgs);

const showAnswerTool: Tool = { name: "show_answer", description: "Shows the answer draft the question card should hold now.", parameters: AnswerArgs };

export const answerSystemPrompt = `You keep the answer draft on a question card while a learner answers it out loud.
The transcript comes from speech recognition: it may contain fillers, stutters, self corrections, recognition errors, and it may stop mid sentence.

Call show_answer with the draft and where it came from, as they should be right now.
- draft: the learner's current answer to the question, as they mean it. Update it as soon as they say an answer; do not wait for them to finish. Leave it "" until they give one. Thinking aloud, weighing options without choosing, working steps, and questions back are not an answer.
- A tentative answer counts once they offer it as theirs ("I'd say about 150", "maybe 150 then").
- Self corrections replace: "100, no wait, 150" gives 150. A later answer replaces an earlier one. Reasons given after the answer do not change it.
- Answer kind number: digits, with the unit when they say one ("six thousand" is "6000", "honderd megabit" is "100 Mb/s"). text: a short phrase in their words. long: their whole answer as one to three clean sentences, only what they said, adding nothing; start as soon as they begin and let it grow.
- Keep the learner's language.
- Words that tell the app to lock or submit the answer ("lock it in", "that's my answer", "go") are not part of the draft.
- from: the stretch of the transcript the draft comes from, copied exactly, character for character, as one piece. For a correction, the corrected words. "" when draft is "".`;

export function answerPrompt(words: string, ask: OpenAsk, draft: string | undefined): string {
  return `Transcript (most recent speech, may end mid sentence):\n"${words}"\n\nOpen question card (answer kind ${ask.kind}):\n"${ask.question}"\n\nCurrent draft: ${draft ? `"${draft}"` : "(empty)"}`;
}

export interface EagerAnswer {
  readonly answer: HeardAnswer;
  hear(words: string): void;
  /** Resolves once the draft is up to date with the newest words. */
  settled(): Promise<void>;
  stop(): void;
}

/** One spoken turn's draft for `ask`: the lock is heard at once, the draft follows the model. */
export function eagerAnswer({ ask, draft, models, onChange, timeout }: { ask: OpenAsk; draft?: string | undefined; models: () => readonly TutorModel[]; onChange: () => void; timeout?: number }): EagerAnswer {
  let answer: HeardAnswer = { ask: ask.id, ...(draft ? { draft } : {}) };
  const asking = eager<{ draft: string; from: string }>({
    models,
    timeout,
    ask: (model, words, signal) => call(model, answerPrompt(words, ask, answer.draft), signal),
    onReply(words, reply) {
      if (!reply) return;
      const draft = ask.kind === "number" ? digitize(reply.draft.trim()) : reply.draft.trim();
      const { draft: _, from: __, ...rest } = answer;
      answer = draft ? { ...rest, draft, ...(reply.from && words.includes(reply.from) ? { from: reply.from } : {}) } : rest;
      onChange();
    },
  });
  return {
    get answer() {
      return answer;
    },
    hear(words) {
      const { lock: _, ...rest } = answer;
      answer = saysLock(words) ? { ...rest, lock: true } : rest;
      asking.hear(words);
    },
    settled: () => asking.settled(),
    stop: () => asking.stop(),
  };
}

async function call(model: TutorModel, prompt: string, signal: AbortSignal): Promise<{ draft: string; from: string } | undefined> {
  const args = await toolArguments(model, answerSystemPrompt, prompt, showAnswerTool, signal);
  return checkAnswerArgs.Check(args) ? args : undefined;
}
