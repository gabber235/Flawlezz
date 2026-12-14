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
});
