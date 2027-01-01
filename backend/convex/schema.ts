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

/** What a document is counted in. Word has no pages of its own, so it comes in parts. */
export const unit = v.union(
	v.literal("page"),
	v.literal("slide"),
	v.literal("part"),
);

// Missing on all existing, one-time invites and trials.
export const renewal = v.optional(v.literal("weekly"));

/**
 * The Library texts and documents the learner added to messages. `noteId` is the app's note about
 * one, which they never see (convex/references.ts), and `messageId` the message they added it to:
 * a note itself when they said nothing with it. `document` is set when the note holds only the
 * beginning, and the tutor reads the rest itself.
 */
const added = v.optional(
	v.array(
		v.object({
			noteId: v.string(),
			messageId: v.string(),
			title: v.string(),
			document: v.optional(v.id("materials")),
		}),
	),
);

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
		// A trial lesson runs on our hosted key and is charged to the learner's trial.
		trial: v.optional(v.boolean()),
		// A lesson started from a home proposal or a material opens on the app's note of what it is
		// about, which is the first turn's prompt and which the learner never sees (see
		// home.startLesson and materials.study).
		openingMessageId: v.optional(v.string()),
		// The press of Study this that started the lesson, so a retry finds it again. The material
		// may since be removed: the opening note holds the lesson's own copy.
		launch: v.optional(
			v.object({ key: v.string(), materialId: v.id("materials") }),
		),
		added,
		// When the learner last said something, set by lessons.send, or when they pressed Start on
		// a home proposal or Study this on a material. A lesson nobody spoke in has none, as does
		// one from before this field: lessons.list reads its thread instead.
		lastActivityAt: v.optional(v.number()),
		// The learner's first message, cut short, or the title of the agreed step or material for a
		// lesson started from one, so a list can show what the lesson is about. The learner can
		// give it another name with lessons.rename.
		preview: v.optional(v.string()),
		// When the learner finished the lesson. Saying something in it again clears this.
		finishedAt: v.optional(v.number()),
		// The turn whose reply the learner last stopped, by the order of its messages.
		stoppedOrder: v.optional(v.number()),
	})
		.index("by_thread", ["threadId"])
		.index("by_user", ["userId"])
		.index("by_user_activity", ["userId", "lastActivityAt"])
		.index("by_user_launch", ["userId", "launch.key"])
		.searchIndex("by_preview", {
			searchField: "preview",
			filterFields: ["userId"],
		}),

	// Saved states of a lesson's editable scene (convex/scenes.ts), newest revision current. A
	// row never changes; the oldest are deleted past a limit. The app names each save with
	// `operationId`, so a retry finds its checkpoint instead of adding another.
	sceneCheckpoints: defineTable({
		lessonId: v.id("lessons"),
		revision: v.number(),
		operationId: v.string(),
		scene: v.string(),
	})
		.index("by_lesson_revision", ["lessonId", "revision"])
		.index("by_lesson_operation", ["lessonId", "operationId"]),

	// What the learner drew in a lesson (convex/drawings.ts), one row for each lesson.
	drawings: defineTable({
		lessonId: v.id("lessons"),
		revision: v.number(),
		book: v.string(),
	}).index("by_lesson", ["lessonId"]),

	// What the learner keeps in their Library to study (convex/materials.ts): a text they pasted,
	// or a whole document. `chars` is its length in code points; neither it nor the text changes
	// after it is saved. The app names the save with `saveKey`, so a retry finds the same material
	// instead of adding it twice.
	materials: defineTable({
		userId: v.string(),
		saveKey: v.string(),
		title: v.string(),
		chars: v.number(),
		// Only a document has the rest. `blank` counts its pages without text, such as scans, and
		// `file` is the original PDF, which its pages are drawn from.
		unit: v.optional(unit),
		pages: v.optional(v.number()),
		blank: v.optional(v.number()),
		file: v.optional(v.id("_storage")),
	})
		.index("by_user", ["userId"])
		.index("by_user_save", ["userId", "saveKey"]),

	// The text of each material that is no document, apart from it so that listing a Library and
	// adding up its size read no texts.
	materialTexts: defineTable({
		materialId: v.id("materials"),
		text: v.string(),
	}).index("by_material", ["materialId"]),

	// The pages of each document, numbered from 1 as the learner counts them. `picture` is the
	// page as it looks, drawn when the tutor first looks at it (convex/pageDrawing.ts).
	materialPages: defineTable({
		materialId: v.id("materials"),
		userId: v.string(),
		number: v.number(),
		text: v.string(),
		picture: v.optional(v.id("_storage")),
	})
		.index("by_material", ["materialId", "number"])
		.searchIndex("by_text", {
			searchField: "text",
			filterFields: ["userId", "materialId"],
		}),

	// What a document is about, a few pages at a time, for one the tutor chose to index
	// (convex/documentIndex.ts). `claimedAt` is when a reader last took the section on.
	materialSections: defineTable({
		materialId: v.id("materials"),
		first: v.number(),
		last: v.number(),
		tries: v.number(),
		claimedAt: v.optional(v.number()),
		found: v.optional(
			v.object({
				title: v.string(),
				summary: v.string(),
				ideas: v.array(v.string()),
			}),
		),
	}).index("by_material", ["materialId", "first"]),

	// A picture the learner showed the tutor (convex/pictures.ts). `threadId` is the conversation
	// it was sent in; without one it was uploaded and not sent yet.
	pictures: defineTable({
		userId: v.string(),
		file: v.id("_storage"),
		type: v.string(),
		// Both are set when it is sent, which happens once.
		threadId: v.optional(v.string()),
		messageId: v.optional(v.string()),
	})
		.index("by_user_thread", ["userId", "threadId"])
		.index("by_thread", ["threadId"]),

	// What a learner said aloud, for the tutor to hear (convex/recordings.ts). `turn` tags the
	// message it goes with; without one it was not sent yet. Deleted within minutes either way.
	recordings: defineTable({
		userId: v.string(),
		file: v.id("_storage"),
		type: v.string(),
		turn: v.optional(v.string()),
		place: v.optional(v.number()),
	}).index("by_user_turn", ["userId", "turn"]),

	// One visit to the home chat: a fresh Agent thread each time the learner comes to the home
	// screen on purpose, where the tutor proposes what to do next and plans with them. A visit
	// is never a lesson: it is not listed with lessons and the tutor grades nothing in it. The
	// app names the visit with `visitKey`, so a reconnect finds the same visit instead of a new
	// one. `openingMessageId` is the app's note the visit started from, which the learner never
	// sees.
	homeVisits: defineTable({
		userId: v.string(),
		visitKey: v.string(),
		threadId: v.string(),
		provider,
		trial: v.optional(v.boolean()),
		openingMessageId: v.string(),
		added,
		// What the tutor last proposed with propose_next; proposing again replaces it, under a
		// new `id`, so a Start the learner pressed on an older one is told it changed.
		proposal: v.optional(
			v.object({
				id: v.string(),
				pick: v.object({
					title: v.string(),
					why: v.string(),
					minutes: v.optional(v.number()),
					scope: v.optional(v.string()),
				}),
				alternatives: v.array(v.object({ title: v.string(), why: v.string() })),
			}),
		),
		// The lessons started from this visit's proposals, one per proposal, so pressing Start
		// again (a double tap or a retry) returns the same lesson.
		starts: v.optional(
			v.array(v.object({ proposalId: v.string(), threadId: v.string() })),
		),
		// The turn whose reply the learner last stopped, by the order of its messages.
		stoppedOrder: v.optional(v.number()),
	})
		.index("by_user_visit", ["userId", "visitKey"])
		.index("by_thread", ["threadId"])
		.index("by_user", ["userId"]),

	// An invite to a free trial on our key. Only the code's hash is kept; the code is shown
	// once, when it is made.
	invites: defineTable({
		codeHash: v.string(),
		budgetUsd: v.number(),
		days: v.number(),
		renewal,
		note: v.optional(v.string()),
		createdBy: v.string(),
		redeemedBy: v.optional(v.string()),
		redeemedAt: v.optional(v.number()),
		revoked: v.optional(v.boolean()),
	}).index("by_code", ["codeHash"]),

	// For weekly allowances these are the spend and end of the last recorded
	// period. The current period is derived on read and persisted with usage.
	trials: defineTable({
		userId: v.string(),
		inviteId: v.id("invites"),
		budgetUsd: v.number(),
		spentUsd: v.number(),
		endsAt: v.number(),
		renewal,
		ended: v.optional(v.boolean()),
	}).index("by_user", ["userId"]),

	// Every model call's tokens and, where the provider reports it, its cost. Kept for budgets
	// and usage whether or not the learner opted out of logs: it holds no lesson content.
	usage: defineTable({
		userId: v.string(),
		threadId: v.optional(v.string()),
		kind: v.union(
			v.literal("tutor"),
			v.literal("judge"),
			v.literal("embed"),
			v.literal("search"),
			v.literal("speech"),
			v.literal("index"),
		),
		provider: v.string(),
		model: v.string(),
		inputTokens: v.number(),
		outputTokens: v.number(),
		costUsd: v.optional(v.number()),
		trial: v.boolean(),
	}).index("by_user", ["userId"]),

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

	// Every call to the MCP server's admin tools, with who made it.
	mcpCalls: defineTable({
		userId: v.string(),
		email: v.string(),
		tool: v.string(),
		args: v.string(),
		ok: v.boolean(),
		error: v.optional(v.string()),
		ms: v.number(),
	}),

	// Learners who opted out of logging. Everyone else is logged, as said at sign up.
	logOptOuts: defineTable({ userId: v.string() }).index("by_user", ["userId"]),
});
