import { defineSchema, defineTable } from "convex/server";
import { v } from "convex/values";

/** The model providers a learner can bring their own key for. */
export const provider = v.union(
	v.literal("anthropic"),
	v.literal("openai"),
	v.literal("google"),
	v.literal("openrouter"),
);
export type Provider = typeof provider.type;

// People, sessions and sign in methods live in the Better Auth component's own tables. Our
// tables refer to a person by the Better Auth user id, which is the subject of their Convex
// identity.
export default defineSchema({
	// A learner's own model key, sealed with AES-GCM under the deployment's KEYS_SECRET. Only
	// the backend opens it, to call the model; no function returns it to an app.
	modelKeys: defineTable({
		userId: v.string(),
		provider,
		sealed: v.string(),
		hint: v.string(),
	}).index("by_user_provider", ["userId", "provider"]),

	// A lesson is one Agent thread, owned by one learner, answered on the key of the provider
	// chosen when it started.
	lessons: defineTable({
		userId: v.string(),
		threadId: v.string(),
		provider,
	}).index("by_thread", ["threadId"]),

	// One model call of a lesson. The row holds what a list needs; the file holds the call as
	// sent and received. The nightly archive moves rows older than LOGS_LIVE_DAYS to R2.
	logs: defineTable({
		userId: v.string(),
		threadId: v.string(),
		provider: v.string(),
		model: v.string(),
		inputTokens: v.number(),
		outputTokens: v.number(),
		file: v.id("_storage"),
	}).index("by_user", ["userId"]),

	// What the tutor keeps about a learner: facts, plans, preferences and teaching rules, one
	// per key. A note found again by meaning carries its embedding and the model that made it;
	// notes from another model are embedded again when meaning search needs them.
	notes: defineTable({
		userId: v.string(),
		key: v.string(),
		text: v.string(),
		embedding: v.optional(v.bytes()),
		embedModel: v.optional(v.string()),
	})
		.index("by_user_key", ["userId", "key"])
		.searchIndex("by_text", { searchField: "text", filterFields: ["userId"] }),

	// The notes recalled for one learner message, kept so every later turn puts the same text
	// after that message again: the context stays the same from turn to turn, and a note still
	// in context is not recalled twice. `turn` tags the message (see lessons.send).
	recalls: defineTable({
		threadId: v.string(),
		turn: v.string(),
		candidates: v.array(v.id("notes")),
		kept: v.array(v.id("notes")),
		text: v.string(),
	}).index("by_thread_turn", ["threadId", "turn"]),

	// A short profile that stays in the tutor's instructions, and the memory helpers switch:
	// with helpers off a lesson on the learner's own key makes no embedding or judge calls.
	profiles: defineTable({
		userId: v.string(),
		goal: v.optional(v.string()),
		examDate: v.optional(v.string()),
		helpersOff: v.optional(v.boolean()),
	}).index("by_user", ["userId"]),

	// How well a learner knows one idea, as an FSRS card fed by the tutor's grades. `card` is
	// the scheduler's card with its dates as milliseconds; `due` repeats its due date to index.
	ideas: defineTable({
		userId: v.string(),
		name: v.string(),
		card: v.any(),
		due: v.number(),
	})
		.index("by_user_name", ["userId", "name"])
		.index("by_user_due", ["userId", "due"]),

	// Every grade, as the scheduler's review log, so FSRS can be fitted to a learner later.
	reviews: defineTable({
		userId: v.string(),
		ideaId: v.id("ideas"),
		revlog: v.any(),
	}).index("by_idea", ["ideaId"]),

	// Learners who opted out of logging. Everyone else is logged, as said at sign up.
	logOptOuts: defineTable({ userId: v.string() }).index("by_user", ["userId"]),
});
