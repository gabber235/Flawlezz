// The tutor's tools: notes, recall, the learner's profile and grades of what they know, and in
// the home chat the next step it proposes.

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
};

/** The home chat's tools: the lesson's, without grade, and with propose_next. */
export const homeTools = {
	remember,
	forget,
	recall,
	update_profile: updateProfile,
	propose_next: proposeNext,
};
