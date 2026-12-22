// Knowledge strength: how well a learner knows each idea, as an FSRS card. The tutor grades
// each answer about an idea (again, hard, good, easy); FSRS turns the grades into a strength
// that decays and a date to come back to it.

import { ConvexError, v } from "convex/values";
import {
	DEFAULT_MAXIMUM_INTERVAL,
	dateChrono,
	defaultLearningSteps,
	defaultRelearningSteps,
	defineScheduler,
	Rating,
	schedulerDesiredRetentionMiddleware,
	schedulerFuzzingMiddleware,
	schedulerLearningStepsMiddleware,
	schedulerMaximumIntervalMiddleware,
	schedulerMonotonicIntervalMiddleware,
	schedulerScheduledDaysMiddleware,
	schedulerStatsMiddleware,
} from "ts-fsrs";
import { FSRS7Model, migrateFSRS7Parameters } from "ts-fsrs/models/fsrs-7";
import { internalMutation, query } from "./_generated/server.js";
import { signedIn } from "./auth.ts";

export const grades = ["again", "hard", "good", "easy"] as const;
export const grade = v.union(...grades.map((g) => v.literal(g)));
type Grade = (typeof grades)[number];

const ratings = {
	again: Rating.Again,
	hard: Rating.Hard,
	good: Rating.Good,
	easy: Rating.Easy,
} as const;

// FSRS-7 with its preset weights and no fuzz, so a grade always gives the same date. Fitting
// the weights to a learner's reviews comes later. This is ts-fsrs's DefaultScheduler built
// from its parts: DefaultScheduler loads the model with a dynamic import, which the Convex
// runtime does not support. test/memory.test.ts checks both give the same dates.
export const scheduler = defineScheduler({
	model: FSRS7Model,
	chrono: dateChrono,
})
	.use(
		schedulerDesiredRetentionMiddleware,
		schedulerFuzzingMiddleware,
		schedulerStatsMiddleware,
		schedulerScheduledDaysMiddleware,
		schedulerLearningStepsMiddleware,
		schedulerMaximumIntervalMiddleware,
		schedulerMonotonicIntervalMiddleware,
	)
	.create({
		config: {
			fractionalDays: true,
			weights: migrateFSRS7Parameters(undefined),
			enableShortTerm: true,
			desiredRetention: 0.9,
			learningSteps: [...defaultLearningSteps],
			relearningSteps: [...defaultRelearningSteps],
			allowModelOverride: true,
			enableFuzz: false,
			maximumInterval: DEFAULT_MAXIMUM_INTERVAL,
		},
	});
const fsrs = async () => scheduler;

// Convex stores no Dates: the scheduler's dates are kept as milliseconds.
const dateFields = ["dueAt", "lastReviewAt", "reviewTime"] as const;
type Stored = Record<string, unknown>;
function toStored(value: object): Stored {
	const out: Stored = { ...value };
	for (const f of dateFields) {
		const d = out[f];
		if (d instanceof Date) out[f] = d.getTime();
	}
	return out;
}
function fromStored(value: Stored): Stored {
	const out: Stored = { ...value };
	for (const f of dateFields) {
		const d = out[f];
		if (typeof d === "number") out[f] = new Date(d);
	}
	return out;
}

const day = 24 * 60 * 60 * 1000;

export function ideaName(name: string): string {
	const n = name.trim().toLowerCase().replace(/\s+/g, " ");
	if (!n || n.length > 120) {
		throw new ConvexError("An idea's name is 1 to 120 characters");
	}
	return n;
}

/** Records the tutor's grade of an answer about an idea; returns days until it is due. */
export const gradeFor = internalMutation({
	args: { userId: v.string(), name: v.string(), grade },
	returns: v.object({ dueInDays: v.number() }),
	handler: async (ctx, args) => {
		const s = await fsrs();
		const now = new Date(Date.now());
		const name = ideaName(args.name);
		const old = await ctx.db
			.query("ideas")
			.withIndex("by_user_name", (q) =>
				q.eq("userId", args.userId).eq("name", name),
			)
			.unique();
		type Card = Parameters<typeof s.review>[0]["card"];
		const card = old
			? (fromStored(old.card) as unknown as Card)
			: s.newCard({ now });
		const { card: next, revlog } = s.review({
			card,
			now,
			grade: ratings[args.grade as Grade],
		});
		const row = {
			userId: args.userId,
			name,
			card: toStored(next),
			due: next.dueAt.getTime(),
		};
		const ideaId = old
			? (await ctx.db.replace(old._id, row), old._id)
			: await ctx.db.insert("ideas", row);
		await ctx.db.insert("reviews", {
			userId: args.userId,
			ideaId,
			revlog: toStored(revlog),
		});
		return {
			dueInDays: Math.max(
				0,
				Math.round(((row.due - now.getTime()) / day) * 10) / 10,
			),
		};
	},
});

/**
 * The learner's ideas: strength is the chance they recall it now (0 to 1), due is when the
 * tutor should come back to it.
 */
export const list = query({
	args: {},
	returns: v.array(
		v.object({ name: v.string(), strength: v.number(), due: v.number() }),
	),
	handler: async (ctx) => {
		const userId = await signedIn(ctx);
		const s = await fsrs();
		const now = new Date(Date.now());
		const rows = await ctx.db
			.query("ideas")
			.withIndex("by_user_due", (q) => q.eq("userId", userId))
			.take(1000);
		return rows.map((r) => {
			const card = fromStored(r.card) as unknown as Parameters<
				typeof s.model.forgettingCurve
			>[0] & { lastReviewAt: Date | null };
			const since = card.lastReviewAt
				? s.chrono.difference(card.lastReviewAt, now)
				: 0;
			return {
				name: r.name,
				strength: card.lastReviewAt ? s.model.forgettingCurve(card, since) : 0,
				due: r.due,
			};
		});
	},
});
