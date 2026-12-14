// The tutor: one Agent whose model is picked per turn, on the learner's own key.

import type { LanguageModelV4 } from "@ai-sdk/provider";
import { Agent, mockModel } from "@convex-dev/agent";
import { ConvexError } from "convex/values";
import { components, internal } from "./_generated/api.js";
import type { DataModel } from "./_generated/dataModel.js";
import type { ActionCtx } from "./_generated/server.js";
import { openKey } from "./keys.ts";
import { onCallUsage, onRawCall } from "./logs.ts";
import { tutorModel } from "./models.ts";
import { tutorInstructions } from "./prompt.ts";

/**
 * A scripted reply, streamed a word at a time. A deployment with TUTOR_SCRIPT=1 answers every
 * turn with it instead of a real model, so tests and local runs need no key.
 */
export const scriptedReply =
	"Before we start: if a router keeps one entry per sender and a sender crashes without a word, what happens to its entry?";

const scripted = () =>
	mockModel({
		content: [{ type: "text", text: scriptedReply }],
		chunkDelayInMs: 20,
	});

// Every turn picks its model in prepareCall below. The Agent needs a default; this one fails,
// so a turn that skipped the pick can never answer with something else.
const noModel = () => {
	throw new Error("The tutor's model is picked per turn in prepareCall");
};

export const tutor = new Agent(components.agent, {
	name: "Tutor",
	instructions: tutorInstructions,
	languageModel: mockModel({ doGenerate: noModel, doStream: noModel }),
	rawRequestResponseHandler: onRawCall,
	usageHandler: onCallUsage,
});

async function modelFor(
	ctx: ActionCtx,
	threadId: string,
): Promise<LanguageModelV4> {
	if (process.env.TUTOR_SCRIPT === "1") {
		return scripted();
	}
	const lesson = await ctx.runQuery(internal.lessons.byThread, { threadId });
	if (!lesson) {
		throw new ConvexError("No such lesson");
	}
	const key = await openKey(ctx, lesson.userId, lesson.provider);
	if (key === null) {
		throw new ConvexError("Connect a model first");
	}
	return tutorModel(lesson.provider, key);
}

/**
 * A turn's reply, run as a durable job: the prompt's save schedules it in the same
 * transaction, and the Agent runs it again after a crash or a deploy.
 */
export const reply = tutor.generateAction<object, DataModel>({
	prepareCall: async (ctx, { threadId }) => ({
		model: await modelFor(ctx, threadId),
	}),
});
