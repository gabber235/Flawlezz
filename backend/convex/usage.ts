// Usage: tokens and cost of every model call: the tutor's, memory's helpers', web searches', live
// speech's and document indexes'.
// A trial lesson's calls are charged to the learner's trial.

import { v } from "convex/values";
import { internalMutation, internalQuery } from "./_generated/server.js";
import { trialOf, trialPeriod } from "./trials.ts";

// Our hosted trial model's price per million tokens, used only when OpenRouter does not
// report a call's cost, so a trial is never charged nothing.
const fallbackPrice = { input: 2, output: 10 };

/**
 * What a call cost, from what OpenRouter reports when asked (models.ts sets usage.include):
 * its own charge plus, for a call on a provider key we bring to OpenRouter (BYOK), what the
 * provider charged that key. Undefined when the call reports no cost.
 */
export function reportedCost(providerMetadata: unknown): number | undefined {
	const usage = (
		providerMetadata as {
			openrouter?: {
				usage?: {
					cost?: unknown;
					costDetails?: { upstreamInferenceCost?: unknown };
				};
			};
		}
	)?.openrouter?.usage;
	const cost = usage?.cost;
	if (typeof cost !== "number") return undefined;
	const upstream = usage?.costDetails?.upstreamInferenceCost;
	return cost + (typeof upstream === "number" ? upstream : 0);
}

const kind = v.union(
	v.literal("tutor"),
	v.literal("judge"),
	v.literal("embed"),
	v.literal("search"),
	v.literal("speech"),
	v.literal("index"),
);

export const record = internalMutation({
	args: {
		userId: v.string(),
		threadId: v.optional(v.string()),
		kind,
		provider: v.string(),
		model: v.string(),
		inputTokens: v.number(),
		outputTokens: v.number(),
		costUsd: v.optional(v.number()),
		trial: v.boolean(),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		const costUsd =
			args.costUsd ??
			(args.trial
				? (args.inputTokens * fallbackPrice.input +
						args.outputTokens * fallbackPrice.output) /
					1e6
				: undefined);
		await ctx.db.insert("usage", { ...args, costUsd });
		if (args.trial && costUsd) {
			const trial = await trialOf(ctx.db, args.userId);
			if (trial) {
				// Reset and debit in the same transaction, including the first
				// concurrent tutor or helper calls after a weekly boundary.
				const { endsAt, spentUsd } = trialPeriod(trial, Date.now());
				await ctx.db.patch(trial._id, { endsAt, spentUsd: spentUsd + costUsd });
			}
		}
		return null;
	},
});

/**
 * Usage since a time, per learner and model: calls, tokens and known cost. Cost is known for
 * OpenRouter and trial calls; other providers report tokens only.
 */
export const summary = internalQuery({
	args: { since: v.number(), userId: v.optional(v.string()) },
	returns: v.array(
		v.object({
			userId: v.string(),
			model: v.string(),
			trial: v.boolean(),
			calls: v.number(),
			inputTokens: v.number(),
			outputTokens: v.number(),
			costUsd: v.number(),
		}),
	),
	handler: async (ctx, args) => {
		const rows = args.userId
			? await ctx.db
					.query("usage")
					.withIndex("by_user", (q) =>
						q
							.eq("userId", args.userId as string)
							.gte("_creationTime", args.since),
					)
					.take(20_000)
			: await ctx.db
					.query("usage")
					.withIndex("by_creation_time", (q) =>
						q.gte("_creationTime", args.since),
					)
					.take(20_000);
		const totals = new Map<
			string,
			{
				userId: string;
				model: string;
				trial: boolean;
				calls: number;
				inputTokens: number;
				outputTokens: number;
				costUsd: number;
			}
		>();
		for (const r of rows) {
			const key = `${r.userId}|${r.model}|${r.trial}`;
			const t = totals.get(key) ?? {
				userId: r.userId,
				model: r.model,
				trial: r.trial,
				calls: 0,
				inputTokens: 0,
				outputTokens: 0,
				costUsd: 0,
			};
			t.calls++;
			t.inputTokens += r.inputTokens;
			t.outputTokens += r.outputTokens;
			t.costUsd += r.costUsd ?? 0;
			totals.set(key, t);
		}
		return [...totals.values()].map((t) => ({
			...t,
			costUsd: Math.round(t.costUsd * 10_000) / 10_000,
		}));
	},
});
