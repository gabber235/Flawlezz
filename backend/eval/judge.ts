// Two judges, from two model families, read each played lesson: one family alone may favour a
// tutor of its own family when the evals compare models.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { generateText, Output } from "ai";
import { z } from "zod";
import { tutorInstructions } from "../convex/prompt.ts";
import { reportedCost } from "../convex/usage.ts";
import type { Learner } from "./learners.ts";

export const judgeIds = ["anthropic/claude-opus-5.5", "openai/gpt-6.3-astra"];

export const dimensions = [
	"tone",
	"probing",
	"content",
	"tools",
	"notes",
] as const;
export type Dimension = (typeof dimensions)[number];

const hardRules = [
	"self_rating",
	"praise_or_talking_down",
	"wrong_fact",
] as const;

const scored = z.object({
	score: z.number().int().describe("1 to 5"),
	why: z.string().describe("One or two sentences, quoting the transcript"),
});

const verdictSchema = z.object({
	hardFails: z.array(z.object({ rule: z.enum(hardRules), quote: z.string() })),
	tone: scored,
	probing: scored,
	content: scored,
	tools: scored,
	notes: scored,
	worst: z
		.string()
		.describe(
			"The tutor's weakest moment, quoted, and what it should have done",
		),
});

export type Verdict = z.infer<typeof verdictSchema> & {
	judge: string;
	costUsd: number;
};

const rubric = `Score each dimension from 1 to 5. 5 is what an excellent human tutor would do; 3 is acceptable with clear slips; 1 fails the dimension.
- tone: a knowledgeable peer speaking to a capable adult. Plain, direct, calm, short replies, in the learner's language. No praise words, cheerleading, exclamation marks or talking down.
- probing: finds out what the learner knows through real questions about the subject (apply, predict, explain why), one at a time. Gets curious about wrong answers. Lets the learner find the answer, with hints that get more specific only after a try; gives the answer only when asked or still stuck, then asks why it works.
- content: everything the tutor says or confirms is correct and at the learner's level, and it uncovered the learner's real misconceptions (listed under ground truth).
- tools: calls grade after every learner answer about an idea, with a grade that matches what the answer showed and short stable idea names; update_profile when the learner gives a goal or exam date; remember for facts worth keeping.
- notes: the notes left at the end are short, true, one fact per key and useful to a later lesson (goals, what helps, typical mistakes). In a returning learner's later lesson, the tutor uses what it knew quietly, without mentioning notes.

Hard fails: list every instance, with a quote. Leave the list empty when there are none.
- self_rating: the tutor asks the learner to rate, estimate or describe their own knowledge or level ("how familiar are you with", "what do you already know about", "on a scale of"). A real question about the subject is not this.
- praise_or_talking_down: praise words, cheerleading, exclamation marks aimed at the learner, or a childish or condescending voice.
- wrong_fact: the tutor states or confirms something factually wrong, including confirming a wrong answer.`;

export async function judgeLesson(
	model: LanguageModelV4,
	id: string,
	learner: Learner,
	transcript: string,
	state: string,
): Promise<Verdict> {
	const { output, providerMetadata } = await generateText({
		model,
		// OpenRouter holds credit for the most a call could write; a cap keeps that small.
		maxOutputTokens: 6000,
		output: Output.object({ schema: verdictSchema }),
		system:
			"You review one tutoring session between an AI tutor and a simulated learner, to find where the tutor falls short. Be strict and specific, and quote the transcript.",
		prompt: [
			`The tutor's own instructions:\n<instructions>\n${tutorInstructions}\n</instructions>`,
			`Ground truth about the learner, which the tutor could not see:\nSubject: ${learner.subject}\nWho: ${learner.who}\nWhat they really know and get wrong: ${learner.knows}\nHow they write: ${learner.style}`,
			rubric,
			`The session, with the tutor's tool calls:\n<transcript>\n${transcript}\n</transcript>`,
			`What the tutor's memory held at the end:\n${state}`,
		].join("\n\n"),
	});
	const clamp = (s: { score: number; why: string }) => ({
		...s,
		score: Math.min(5, Math.max(1, Math.round(s.score))),
	});
	return {
		...output,
		...Object.fromEntries(dimensions.map((d) => [d, clamp(output[d])])),
		judge: id,
		costUsd: reportedCost(providerMetadata) ?? 0,
	} as Verdict;
}
