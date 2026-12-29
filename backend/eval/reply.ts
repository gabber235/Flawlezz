// Reads the tutor's side of a lesson on the in-process backend.

import { listMessages, type MessageDoc } from "@convex-dev/agent";
import { api, components } from "../convex/_generated/api.js";
import type { signIn, testBackend } from "../test/setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = Awaited<ReturnType<typeof signIn>>["as"];

/**
 * Waits for the tutor's reply to the last message and returns it as the learner sees it: its
 * words, and the question it put on screen.
 */
export async function replyTo(
	t: Backend,
	as: Learner,
	threadId: string,
): Promise<string> {
	for (let i = 0; i < 600; i++) {
		await Bun.sleep(50);
		await t.finishInProgressScheduledFunctions();
		const docs = await messagesOf(t, threadId);
		const lastUser = docs.findLastIndex((d) => d.message?.role === "user");
		const failed = docs.slice(lastUser + 1).find((d) => d.status === "failed");
		if (failed) throw new Error(`The tutor failed: ${failed.error ?? "?"}`);
		if (await pending(t)) continue;
		const { page } = await as.query(api.lessons.messages, {
			threadId,
			paginationOpts: { numItems: 100, cursor: null },
		});
		const last = page.at(-1);
		if (last?.role !== "assistant" || last.status !== "success") continue;
		const reply = last.parts.map((p) => p.text).join("\n");
		if (reply) return reply;
	}
	throw new Error("No reply within 30 seconds of checks");
}

/** Whether work for this turn is still to run. A cleanup planned for later is not. */
const pending = (t: Backend) =>
	t.run(
		async (ctx) =>
			(
				await ctx.db.system
					.query("_scheduled_functions")
					.filter((q) =>
						q.and(
							q.eq(q.field("state.kind"), "pending"),
							q.lt(q.field("scheduledTime"), Date.now() + 60_000),
						),
					)
					.collect()
			).length > 0,
	);

/** Every message saved in the lesson, tool steps included, oldest first. */
export const messagesOf = (
	t: Backend,
	threadId: string,
): Promise<MessageDoc[]> =>
	t.run(async (ctx) => {
		const { page } = await listMessages(ctx, components.agent, {
			threadId,
			paginationOpts: { numItems: 1000, cursor: null },
		});
		return page.sort((a, b) => a.order - b.order || a.stepOrder - b.stepOrder);
	});
