// The simulated learner: a model playing one learner card against the real tutor.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { generateText } from "ai";
import { reportedCost } from "../convex/usage.ts";
import type { Learner } from "./learners.ts";

export const learnerModelId = "anthropic/claude-sonnet-5.5";

export type Line = { who: "learner" | "tutor"; text: string };

/** The learner's next message, or null when they would end the lesson here. */
export async function learnerSays(
	model: LanguageModelV4,
	learner: Learner,
	lesson: number,
	lines: Line[],
): Promise<{ text: string | null; costUsd: number }> {
	const later =
		lesson > 0
			? "\nThis is a new session a few days after the last one. You remember it only roughly."
			: "";
	const { text, providerMetadata } = await generateText({
		model,
		maxOutputTokens: 1500,
		system: `You play a learner in a tutoring session, to test the tutor. Stay in character the whole time.

Who you are: ${learner.who}
Subject: ${learner.subject}
What you really know and get wrong: ${learner.knows}
How you write: ${learner.style}
Language: ${learner.language}${later}

Rules:
- Write only what the learner says next. No narration, no quotes around it, no stage directions.
- Answer from what this learner knows. Make their mistakes when they come up, and understand only as much as the tutor has actually helped you to; a good explanation can change your mind, a vague one should not.
- Keep your usual length and habits. Do not become more polite, eager or articulate over time.
- Never say or hint that you are simulated or testing anything.
- If this learner would end the session now, write only: [end]`,
		prompt: `The session so far:\n\n${lines.map((l) => `${l.who === "learner" ? "YOU" : "TUTOR"}: ${l.text}`).join("\n\n")}\n\nWrite your next message, and nothing else.`,
	});
	// Drop any markup a model slips in; the learner only ever writes plain text.
	const said = text
		.replace(/<(\w+)[^>]*>[\s\S]*?<\/\1>/g, "")
		.replace(/<[^>]+>/g, "")
		.trim();
	return {
		text: said === "[end]" || !said ? null : said,
		costUsd: reportedCost(providerMetadata) ?? 0,
	};
}
