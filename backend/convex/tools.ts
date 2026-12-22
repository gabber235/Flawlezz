// The tutor's tools: notes, recall, the learner's profile, and in lessons grades of what they
// know and questions to answer on screen, in the home chat the next step it proposes.

import { createTool, type ToolCtx } from "@convex-dev/agent";
import { ConvexError } from "convex/values";
import { z } from "zod";
import { internal } from "./_generated/api.js";
import type { Conversation } from "./conversations.ts";
import { grades } from "./ideas.ts";
import { helpersFor, searchNotes } from "./recall.ts";

/** The lesson or home visit the tool runs in. */
async function lessonOf(ctx: ToolCtx): Promise<Conversation> {
	const found: Conversation | null = ctx.threadId
		? await ctx.runQuery(internal.conversations.byThread, {
				threadId: ctx.threadId,
			})
		: null;
	if (!found) throw new ConvexError("This tool runs inside a lesson");
	return found;
}

export const remember = createTool({
	description:
		"Keep a short note about the learner for later lessons: a goal, plan, preference, what helps them, or a mistake they tend to make. One fact per key; writing an existing key replaces that note.",
	inputSchema: z.object({
		key: z.string().describe("A short name for the note, such as 'exam date'"),
		text: z.string().describe("The note itself, one or two sentences"),
	}),
	execute: async (ctx, { key, text }): Promise<string> => {
		const { userId } = await lessonOf(ctx);
		await ctx.runMutation(internal.notes.writeFor, { userId, key, text });
		return `Noted under "${key}".`;
	},
});

export const forget = createTool({
	description: "Delete a note that is wrong or no longer true, by its key.",
	inputSchema: z.object({ key: z.string() }),
	execute: async (ctx, { key }): Promise<string> => {
		const { userId } = await lessonOf(ctx);
		const gone: boolean = await ctx.runMutation(internal.notes.removeFor, {
			userId,
			key,
		});
		return gone ? `Deleted "${key}".` : `There is no note "${key}".`;
	},
});

export const recall = createTool({
	description:
		"Search all notes about the learner, by words and by meaning, when you need something that was not placed after their message.",
	inputSchema: z.object({ query: z.string() }),
	execute: async (ctx, { query }): Promise<string> => {
		const lesson = await lessonOf(ctx);
		const helpers = await helpersFor(ctx, lesson);
		const notes = await searchNotes(ctx, lesson.userId, query, helpers, 5);
		return notes.length
			? notes.map((n) => `- ${n.key}: ${n.text}`).join("\n")
			: "No notes match.";
	},
});

export const grade = createTool({
	description:
		"Grade how well the learner's last answer showed they know one idea: again (did not know it), hard (got there with effort or help), good (knew it), easy (knew it at once and could use it). Grade what the answer showed, never what the learner says about themselves.",
	inputSchema: z.object({
		idea: z
			.string()
			.describe("The idea's short, stable name, such as 'subnet masks'"),
		grade: z.enum(grades),
	}),
	execute: async (ctx, { idea, grade }): Promise<string> => {
		const { userId, place } = await lessonOf(ctx);
		// The home chat is not offered this tool; this holds even if a model calls it anyway.
		if (place !== "lesson") return "Grades are given in lessons only.";
		const { dueInDays }: { dueInDays: number } = await ctx.runMutation(
			internal.ideas.gradeFor,
			{
				userId,
				name: idea,
				grade,
			},
		);
		return `Graded. Come back to it in ${dueInDays} days.`;
	},
});

export const updateProfile = createTool({
	description:
		"Update the learner's profile when they tell you their goal or exam date. An empty string clears a field.",
	inputSchema: z.object({
		goal: z.string().optional(),
		examDate: z.string().optional().describe("YYYY-MM-DD"),
	}),
	execute: async (ctx, change): Promise<string> => {
		const { userId } = await lessonOf(ctx);
		await ctx.runMutation(internal.profile.setFor, { userId, ...change });
		return "Profile updated.";
	},
});

const prompt = z.string().trim().min(1).max(600);
const options = z
	.array(z.string().trim().min(1).max(200))
	.min(2)
	.max(6)
	.refine((all) => new Set(all).size === all.length);

/** A question as the learner sees it. It has no place for the right answer. */
const question = z.discriminatedUnion("kind", [
	z.object({ kind: z.literal("choice"), prompt, options }),
	z.object({ kind: z.literal("order"), prompt, options }),
	z.object({
		kind: z.literal("number"),
		prompt,
		unit: z
			.string()
			.trim()
			.max(20)
			.optional()
			.transform((unit) => unit || undefined),
	}),
]);
export type Question = z.infer<typeof question>;

/** The question a tool's result put on screen, or undefined for any other result. */
export const questionIn = (result: {
	toolName: string;
	output: unknown;
}): Question | undefined =>
	result.toolName === "ask_question"
		? question.safeParse(result.output).data
		: undefined;

/** The items in a random order that is never the given one. */
function mixed(items: string[]): string[] {
	const drawn = items
		.map((item) => ({ item, at: Math.random() }))
		.sort((a, b) => a.at - b.at)
		.map(({ item }) => item);
	return drawn.every((item, i) => item === items[i])
		? drawn.toReversed()
		: drawn;
}

// Its result is the question exactly as shown: lessons.messages reads it from there, and the
// tutor sees the order the learner was given. A question ends the turn (convex/tutor.ts).
export const askQuestion = createTool({
	description:
		"Put one question on the learner's screen that they can answer by touch: choice (pick one option), order (put items in the right order) or number (give a value). It ends your reply, so write what you want to say before it. The learner can still answer in their own words.",
	// One flat object, because providers refuse a union as a tool's input.
	inputSchema: z
		.object({
			kind: z.enum(["choice", "order", "number"]),
			prompt: z
				.string()
				.describe(
					"The question as the learner reads it, in their language, without the answer or a hint at it",
				),
			options: z
				.array(z.string())
				.optional()
				.describe(
					"For choice and order: 2 to 6 different short texts, without letters or numbers in front. For order, list them in the right order; the app mixes them.",
				),
			unit: z
				.string()
				.optional()
				.describe("For number: the unit the answer is in, such as 'ms'"),
		})
		.refine((asked) => question.safeParse(asked).success, {
			message:
				"A question needs a prompt of at most 600 characters. choice and order need 2 to 6 different options of at most 200 characters; a unit is at most 20.",
		}),
	execute: async (ctx, asked): Promise<Question | string> => {
		const { place } = await lessonOf(ctx);
		if (place !== "lesson")
			return "Questions are put on screen in lessons only.";
		const shown = question.parse(asked);
		return shown.kind === "order"
			? { ...shown, options: mixed(shown.options) }
			: shown;
	},
});

const step = {
	title: z
		.string()
		.max(120)
		.describe(
			"What the learner would do, in a few words, such as 'Subnet masks'",
		),
	why: z
		.string()
		.max(300)
		.describe("Why this now, in one sentence built on what you know of them"),
};

export const proposeNext = createTool({
	description:
		"Propose the learner's next step on the home screen: one clear pick and at most two smaller alternatives. The app shows them with a Start button the learner presses themselves. Proposing again replaces the last proposal.",
	inputSchema: z.object({
		pick: z.object({
			...step,
			minutes: z
				.number()
				.int()
				.min(1)
				.max(180)
				.optional()
				.describe("About how long it takes"),
			scope: z
				.string()
				.max(300)
				.optional()
				.describe(
					"What the lesson covers and leaves out, in one sentence, when you agreed on it",
				),
		}),
		alternatives: z.array(z.object(step)).max(2).default([]),
	}),
	execute: async (ctx, proposal): Promise<string> => {
		const { threadId, place } = await lessonOf(ctx);
		if (place !== "home") return "Next steps are proposed on the home screen.";
		await ctx.runMutation(internal.home.propose, { threadId, proposal });
		return "Shown with a Start button.";
	},
});

export const tutorTools = {
	remember,
	forget,
	recall,
	grade,
	update_profile: updateProfile,
	ask_question: askQuestion,
};

/** The home chat's tools: the lesson's, without grade and questions, and with propose_next. */
export const homeTools = {
	remember,
	forget,
	recall,
	update_profile: updateProfile,
	propose_next: proposeNext,
};

/** What the app may tell the learner about each tool at work: never what went in or came out. */
const activities = {
	remember: "noting",
	forget: "forgetting",
	recall: "recalling",
	grade: "grading",
	update_profile: "updating_profile",
	ask_question: "asking",
	propose_next: "proposing",
} as const satisfies Record<
	keyof typeof tutorTools | keyof typeof homeTools,
	string
>;
export type Activity = (typeof activities)[keyof typeof activities];

export const activityOf = (toolName: unknown): Activity | undefined =>
	new Map<unknown, Activity>(Object.entries(activities)).get(toolName);
