// The tutor's memory tools: notes, recall, the learner's profile and grades of what they know.

import { createTool, type ToolCtx } from "@convex-dev/agent";
import { ConvexError } from "convex/values";
import { z } from "zod";
import { internal } from "./_generated/api.js";
import type { Doc } from "./_generated/dataModel.js";
import { grades } from "./ideas.ts";
import { helpersFor, searchNotes } from "./recall.ts";

async function lessonOf(ctx: ToolCtx): Promise<Doc<"lessons">> {
	const lesson: Doc<"lessons"> | null = ctx.threadId
		? await ctx.runQuery(internal.lessons.byThread, { threadId: ctx.threadId })
		: null;
	if (!lesson) throw new ConvexError("This tool runs inside a lesson");
	return lesson;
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
		const { userId } = await lessonOf(ctx);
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

export const tutorTools = {
	remember,
	forget,
	recall,
	grade,
	update_profile: updateProfile,
};
