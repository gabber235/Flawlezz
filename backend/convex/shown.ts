// What the learner may see of a conversation with the tutor, in a lesson or the home chat.

import {
	listUIMessages,
	type StreamArgs,
	syncStreams,
	type UIMessage,
} from "@convex-dev/agent";
import { getToolName, isToolUIPart } from "ai";
import type { PaginationOptions } from "convex/server";
import { components } from "./_generated/api.js";
import type { QueryCtx } from "./_generated/server.js";
import { type Refusal, refusalIn } from "./refusals.ts";
import { activityOf, type Question, questionIn } from "./tools.ts";

/** A question as plain text, for an app that does not draw questions. */
export const spelledOut = (q: Question) =>
	q.kind === "diagram"
		? [q.description, q.prompt].join("\n\n")
		: q.kind === "network"
			? q.prompt
			: q.kind === "number"
				? `${q.prompt}${q.unit ? ` (${q.unit})` : ""}`
				: q.prompt;

/**
 * What the learner may see of a turn: its words, the pictures they showed, the question it put on screen once the turn is
 * saved, and which kinds of tools it used. Tool inputs, results and ids, the model's reasoning
 * and provider data stay on the server: they hold the tutor's private notes.
 */
export function shownTurn(m: UIMessage) {
	const said = m.parts.flatMap((p) =>
		p.type === "text" && p.text
			? [{ type: "text" as const, text: p.text }]
			: [],
	);
	const pictures =
		m.role === "user"
			? m.parts.flatMap((p) =>
					p.type === "file" && p.mediaType.startsWith("image/") ? [p.url] : [],
				)
			: [];
	const tools = m.parts.filter(isToolUIPart);
	const activity = new Set(
		tools.flatMap((p) => activityOf(getToolName(p)) ?? []),
	);
	const question =
		m.status === "success"
			? tools
					.flatMap(
						(p) =>
							(p.state === "output-available" &&
								questionIn({ toolName: getToolName(p), output: p.output })) ||
							[],
					)
					.at(-1)
			: undefined;
	return {
		id: m.id,
		key: m.key,
		order: m.order,
		stepOrder: m.stepOrder,
		role: m.role,
		status: m.status,
		_creationTime: m._creationTime,
		text: said.map((p) => p.text).join("\n"),
		parts: question
			? [...said, { type: "text" as const, text: spelledOut(question) }]
			: said,
		// Apps before 0.6 know of one picture and one text.
		...(pictures.length ? { pictures, picture: pictures[0] } : {}),
		...(question ? { question } : {}),
		...(activity.size ? { activity: [...activity] } : {}),
	};
}

/** What the learner may see of a piece of a reply being written, as in shownTurn. */
function shownChunk(chunk: {
	type: string;
	[field: string]: unknown;
}): { type: string; [field: string]: unknown }[] {
	switch (chunk.type) {
		case "text-start":
		case "text-end":
			return [{ type: chunk.type, id: chunk.id }];
		case "text-delta":
			return [{ type: chunk.type, id: chunk.id, delta: chunk.delta }];
		// A provider that does not stream a call's input sends only the second.
		case "tool-input-start":
		case "tool-input-available": {
			const activity = activityOf(chunk.toolName);
			return activity ? [{ type: "data-activity", data: activity }] : [];
		}
		default:
			return [];
	}
}

function shownStreams(streams: Awaited<ReturnType<typeof syncStreams>>) {
	if (streams?.kind === "list") {
		return {
			kind: streams.kind,
			messages: streams.messages.map(
				({ streamId, status, order, stepOrder, saved, format }) => ({
					streamId,
					status,
					order,
					stepOrder,
					saved,
					format,
				}),
			),
		};
	}
	// A delta left empty still moves the reader's cursor.
	return (
		streams && {
			kind: streams.kind,
			deltas: streams.deltas.map((d) => ({
				...d,
				parts: d.parts.flatMap(shownChunk),
			})),
		}
	);
}

type Added = { noteId: string; messageId: string; title: string };

/** The messages of a conversation that are the app's own notes, by id. */
export const notesIn = (conversation: {
	openingMessageId?: string;
	added?: Added[];
}): ReadonlySet<string> =>
	new Set([
		...(conversation.openingMessageId ? [conversation.openingMessageId] : []),
		...(conversation.added ?? []).map((a) => a.noteId),
	]);

/**
 * A page of a conversation plus, through streamArgs, the reply still being written, both cut to
 * what the learner may see. The app's notes are left out: the learner never said them. A message
 * they added Library texts or documents to carries their titles as `materials`.
 */
export async function shownMessages(
	ctx: QueryCtx,
	conversation: {
		threadId: string;
		openingMessageId?: string;
		added?: Added[];
		stoppedOrder?: number;
		trial?: boolean;
	},
	args: { paginationOpts: PaginationOptions; streamArgs?: StreamArgs },
) {
	const { threadId, stoppedOrder } = conversation;
	const notes = notesIn(conversation);
	const page = await listUIMessages(ctx, components.agent, {
		threadId,
		paginationOpts: args.paginationOpts,
	});
	const streams = await syncStreams(ctx, components.agent, {
		threadId,
		streamArgs: args.streamArgs,
	});
	return {
		...page,
		page: page.page.flatMap((m) => {
			const materials = (conversation.added ?? [])
				.filter((a) => a.messageId === m.id)
				.map((a) => a.title);
			if (!materials.length) return notes.has(m.id) ? [] : [shownTurn(m)];
			const turn = shownTurn(m);
			return [
				{
					...turn,
					// Added without a word, the message is the note itself.
					...(notes.has(m.id) ? { text: "", parts: [] } : {}),
					materials,
					material: materials[0],
				},
			];
		}),
		streams: shownStreams(streams),
		// The turn the learner stopped: no reply to it is coming.
		stopped: stoppedOrder ?? null,
		// Why the provider would not answer the last turn, or null.
		refusal:
			page.page.at(-1)?.status === "failed"
				? await lastRefusal(ctx, conversation)
				: null,
	};
}

/** On a trial the key is ours, so all the learner can do is wait. */
async function lastRefusal(
	ctx: QueryCtx,
	{ threadId, trial }: { threadId: string; trial?: boolean },
): Promise<Refusal | null> {
	const { page } = await ctx.runQuery(
		components.agent.messages.listMessagesByThreadId,
		{
			threadId,
			order: "desc",
			statuses: ["failed"],
			paginationOpts: { numItems: 1, cursor: null },
		},
	);
	const refusal = refusalIn(page[0]?.error);
	return refusal && trial && refusal !== "busy" ? "outage" : refusal;
}
