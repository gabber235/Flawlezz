// The tutor: one Agent whose model is picked per turn, on the learner's own key.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { Agent, mockModel } from "@convex-dev/agent";
import { stepCountIs } from "ai";
import { ConvexError } from "convex/values";
import { components, internal } from "./_generated/api.js";
import type { DataModel } from "./_generated/dataModel.js";
import type { ActionCtx } from "./_generated/server.js";
import { required } from "./env.ts";
import { openKey } from "./keys.ts";
import { onCallUsage, onRawCall } from "./logs.ts";
import { trialModel, tutorModel } from "./models.ts";
import { profileSection } from "./profile.ts";
import { tutorInstructions } from "./prompt.ts";
import { placeNotes } from "./recall.ts";
import { scriptedTutor } from "./scripted.ts";
import { tutorTools } from "./tools.ts";

export { scriptedReply } from "./scripted.ts";

// Every turn picks its model in prepareCall below. The Agent needs a default; this one fails,
// so a turn that skipped the pick can never answer with something else.
const noModel = () => {
	throw new Error("The tutor's model is picked per turn in prepareCall");
};

export const tutor = new Agent(components.agent, {
	name: "Tutor",
	instructions: tutorInstructions,
	languageModel: mockModel({ doGenerate: noModel, doStream: noModel }),
	tools: tutorTools,
	// A turn may call a few tools before it answers.
	stopWhen: stepCountIs(6),
	contextHandler: placeNotes,
	rawRequestResponseHandler: onRawCall,
	usageHandler: onCallUsage,
});

async function modelFor(
	ctx: ActionCtx,
	threadId: string,
): Promise<LanguageModelV4> {
	const lesson = await ctx.runQuery(internal.lessons.byThread, { threadId });
	if (!lesson) {
		throw new ConvexError("No such lesson");
	}
	if (lesson.trial) {
		// Checked before every turn: a trial that ended or spent its budget answers no more.
		const blocked = await ctx.runQuery(internal.trials.activeTrial, {
			userId: lesson.userId,
		});
		if (blocked) throw new ConvexError(blocked);
	}
	if (process.env.TUTOR_SCRIPT === "1") {
		return scriptedTutor();
	}
	if (lesson.trial) {
		return trialModel(required("HOSTED_OPENROUTER_API_KEY"));
	}
	const key = await openKey(ctx, lesson.userId, lesson.provider);
	if (key === null) {
		throw new ConvexError("Connect a model first");
	}
	// The evals try a candidate model before a switch (backend/eval); unset, the default.
	return tutorModel(
		lesson.provider,
		key,
		process.env.TUTOR_MODEL || undefined,
	);
}

/**
 * A turn's reply, run as a durable job: the prompt's save schedules it in the same
 * transaction, and the Agent runs it again after a crash or a deploy.
 */
export const reply = tutor.generateAction<object, DataModel>({
	prepareCall: async (
		ctx,
		{ threadId, userId },
	): Promise<{ model: LanguageModelV4; instructions: string }> => {
		const shown: { goal: string | null; examDate: string | null } | null =
			userId ? await ctx.runQuery(internal.profile.ofUser, { userId }) : null;
		const profile: string = shown ? profileSection(shown) : "";
		return {
			model: await modelFor(ctx, threadId),
			// The profile goes last: it changes rarely, and only the end of the instructions.
			instructions: [tutorInstructions, profile].filter(Boolean).join("\n\n"),
		};
	},
});
