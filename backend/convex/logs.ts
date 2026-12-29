// Lesson logs: every model call, in detail, for evals, later fine tuning and finding bad
// moments. Recent weeks live in Convex; a nightly job moves older ones to Cloudflare R2. A
// learner can opt out; logs are kept until the account is deleted.

import type {
	RawRequestResponseHandler,
	UsageHandler,
} from "@convex-dev/agent";
import { AwsClient } from "aws4fetch";
import { v } from "convex/values";
import { internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import {
	type ActionCtx,
	type DatabaseReader,
	internalAction,
	internalMutation,
	internalQuery,
	mutation,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { required } from "./env.ts";
import { reportedCost } from "./usage.ts";

const day = 24 * 60 * 60 * 1000;

/** How many days a log stays in Convex before the nightly archive moves it to R2. */
const liveDays = () => Number(process.env.LOGS_LIVE_DAYS ?? 28);

const batch = 50;

const optOutOf = (db: DatabaseReader, userId: string) =>
	db
		.query("logOptOuts")
		.withIndex("by_user", (q) => q.eq("userId", userId))
		.unique();

/** Whether the learner's lessons are logged. They are unless the learner opted out. */
export const kept = query({
	args: {},
	returns: v.boolean(),
	handler: async (ctx) => !(await optOutOf(ctx.db, await signedIn(ctx))),
});

/** Opts the learner out of logging, or back in. Opting out stops new logs only. */
export const keep = mutation({
	args: { on: v.boolean() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const optOut = await optOutOf(ctx.db, userId);
		if (args.on && optOut) await ctx.db.delete(optOut._id);
		if (!(args.on || optOut)) await ctx.db.insert("logOptOuts", { userId });
		return null;
	},
});

export const optedOut = internalQuery({
	args: { userId: v.string() },
	returns: v.boolean(),
	handler: async (ctx, args) => Boolean(await optOutOf(ctx.db, args.userId)),
});

// The Agent reports a model call twice, in order: first what was sent and received, then the
// tokens it used. The first report waits here until the second completes the log.
type Raw = Parameters<RawRequestResponseHandler>[1];
const waiting = new Map<string, Raw>();
const callKey = (a: { threadId?: string; promptMessageId?: string }) =>
	`${a.threadId}:${a.promptMessageId}`;

export const onRawCall: RawRequestResponseHandler = (_ctx, args) => {
	waiting.set(callKey(args), args);
};

/**
 * Logs one model call: the row holds what a list needs, the file holds the call as sent and
 * received. Request bodies carry no keys; providers take those in headers, which are left out.
 * A log that fails to save is reported in the deployment's log and never fails the reply.
 */
export const onCallUsage: UsageHandler = async (ctx, args) => {
	const raw = waiting.get(callKey(args));
	waiting.delete(callKey(args));
	try {
		await meter(ctx, args);
	} catch (error) {
		console.error("Could not record a model call's usage", error);
	}
	try {
		await logCall(ctx, args, raw);
	} catch (error) {
		console.error("Could not log a model call", error);
	}
};

/** Records the call's tokens and cost, and charges a trial lesson's call to the trial. */
async function meter(
	ctx: Parameters<UsageHandler>[0],
	args: Parameters<UsageHandler>[1],
) {
	const { userId, threadId } = args;
	if (!(userId && threadId)) return;
	const lesson: { trial?: boolean } | null = await ctx.runQuery(
		internal.conversations.byThread,
		{ threadId },
	);
	await ctx.runMutation(internal.usage.record, {
		userId,
		threadId,
		kind: "tutor",
		provider: args.provider,
		model: args.model,
		inputTokens: args.usage.inputTokens ?? 0,
		outputTokens: args.usage.outputTokens ?? 0,
		costUsd: reportedCost(args.providerMetadata),
		trial: Boolean(lesson?.trial),
	});
}

/**
 * Leaves the learner's voice out of a log: a recording is for the one turn it was sent in. The
 * words it held are in the log as text.
 */
export function withoutSound(name: string, value: unknown): unknown {
	const part = value as { mediaType?: unknown; type?: unknown } | null;
	return name === "input_audio" ||
		part?.type === "input_audio" ||
		(typeof part?.mediaType === "string" && part.mediaType.startsWith("audio/"))
		? "(a recording, not kept)"
		: value;
}

async function logCall(
	ctx: Parameters<UsageHandler>[0],
	args: Parameters<UsageHandler>[1],
	raw: Raw | undefined,
) {
	const { userId, threadId } = args;
	if (!(userId && threadId)) return;
	if (await ctx.runQuery(internal.logs.optedOut, { userId })) return;
	const record = {
		userId,
		threadId,
		promptMessageId: args.promptMessageId,
		provider: args.provider,
		model: args.model,
		usage: args.usage,
		providerMetadata: args.providerMetadata,
		request: raw?.request,
		response: raw && {
			id: raw.response.id,
			modelId: raw.response.modelId,
			timestamp: raw.response.timestamp,
			body: raw.response.body,
			messages: "messages" in raw.response ? raw.response.messages : undefined,
		},
	};
	const file = await ctx.storage.store(
		new Blob([JSON.stringify(record, withoutSound)], {
			type: "application/json",
		}),
	);
	await ctx.runMutation(internal.logs.add, {
		userId,
		threadId,
		provider: args.provider,
		model: args.model,
		inputTokens: args.usage.inputTokens ?? 0,
		outputTokens: args.usage.outputTokens ?? 0,
		file,
	});
}

export const add = internalMutation({
	args: {
		userId: v.string(),
		threadId: v.string(),
		provider: v.string(),
		model: v.string(),
		inputTokens: v.number(),
		outputTokens: v.number(),
		file: v.id("_storage"),
	},
	returns: v.null(),
	handler: async (ctx, args) => {
		await ctx.db.insert("logs", args);
		return null;
	},
});

// R2 speaks the S3 API. Each log becomes one object, named so an account's logs share a prefix.
export function r2() {
	const client = new AwsClient({
		accessKeyId: required("R2_ACCESS_KEY_ID"),
		secretAccessKey: required("R2_SECRET_ACCESS_KEY"),
		service: "s3",
		region: "auto",
		// Retries server errors and throttling, waiting 50 ms, then 100 ms, then 200 ms.
		retries: 3,
	});
	const base = `${required("R2_ENDPOINT").replace(/\/$/, "")}/${required("R2_BUCKET")}`;
	const send = async (path: string, init?: RequestInit) => {
		const res = await client.fetch(`${base}${path}`, init);
		if (!res.ok) {
			throw new Error(`R2 ${init?.method ?? "GET"} ${path}: ${res.status}`);
		}
		return res;
	};
	return { send };
}

// Account ids are Convex ids, so keys need no escaping.
export const prefixOf = (userId: string) => `logs/${userId}/`;
const objectKey = (log: {
	userId: string;
	_id: string;
	_creationTime: number;
}) =>
	`${prefixOf(log.userId)}${new Date(log._creationTime).toISOString().slice(0, 10)}/${log._id}.json`;

type LogRow = typeof logRow.type;
const logRow = v.object({
	_id: v.id("logs"),
	_creationTime: v.number(),
	userId: v.string(),
	file: v.id("_storage"),
});

export const olderThan = internalQuery({
	args: { before: v.number() },
	returns: v.array(logRow),
	handler: async (ctx, args) => {
		const rows = await ctx.db
			.query("logs")
			.withIndex("by_creation_time", (q) => q.lt("_creationTime", args.before))
			.take(batch);
		return rows.map(({ _id, _creationTime, userId, file }) => ({
			_id,
			_creationTime,
			userId,
			file,
		}));
	},
});

export const ofUser = internalQuery({
	args: { userId: v.string() },
	returns: v.array(logRow),
	handler: async (ctx, args) => {
		const rows = await ctx.db
			.query("logs")
			.withIndex("by_user", (q) => q.eq("userId", args.userId))
			.take(batch);
		return rows.map(({ _id, _creationTime, userId, file }) => ({
			_id,
			_creationTime,
			userId,
			file,
		}));
	},
});

export const drop = internalMutation({
	args: { id: v.id("logs") },
	returns: v.null(),
	handler: async (ctx, args) => {
		const row = await ctx.db.get(args.id);
		if (row) {
			await ctx.storage.delete(row.file);
			await ctx.db.delete(row._id);
		}
		return null;
	},
});

async function dropAll(ctx: ActionCtx, ids: Id<"logs">[]) {
	for (const id of ids) await ctx.runMutation(internal.logs.drop, { id });
}

/**
 * The nightly archive: copies each log older than LOGS_LIVE_DAYS to R2, then deletes it here.
 * A log is deleted only after R2 accepted it, so a failed run leaves it for the next one, and
 * copying it again writes the same object. A full batch schedules the next one.
 */
export const archive = internalAction({
	args: {},
	returns: v.null(),
	handler: async (ctx) => {
		const before = Date.now() - liveDays() * day;
		const rows: LogRow[] = await ctx.runQuery(internal.logs.olderThan, {
			before,
		});
		const { send } = r2();
		for (const row of rows) {
			const blob = await ctx.storage.get(row.file);
			if (blob) {
				await send(`/${objectKey(row)}`, {
					method: "PUT",
					body: await blob.text(),
					headers: { "content-type": "application/json" },
				});
			}
		}
		await dropAll(
			ctx,
			rows.map((r) => r._id),
		);
		if (rows.length === batch) {
			await ctx.scheduler.runAfter(0, internal.logs.archive, {});
		}
		return null;
	},
});

/** Every R2 key under a prefix, page by page. */
export async function listKeys(
	send: ReturnType<typeof r2>["send"],
	prefix: string,
): Promise<string[]> {
	const keys: string[] = [];
	let token: string | undefined;
	do {
		const query = new URLSearchParams({ "list-type": "2", prefix });
		if (token) query.set("continuation-token", token);
		const xml = await (await send(`?${query}`)).text();
		for (const m of xml.matchAll(/<Key>([^<]*)<\/Key>/g)) {
			keys.push(unescapeXml(m[1] ?? ""));
		}
		token = /<IsTruncated>true<\/IsTruncated>/.test(xml)
			? unescapeXml(/<NextContinuationToken>([^<]*)</.exec(xml)?.[1] ?? "")
			: undefined;
	} while (token);
	return keys;
}

const unescapeXml = (s: string) =>
	s
		.replaceAll("&lt;", "<")
		.replaceAll("&gt;", ">")
		.replaceAll("&quot;", '"')
		.replaceAll("&apos;", "'")
		.replaceAll("&amp;", "&");

/**
 * Deletes every log of an account, here and in R2. Account deletion calls this; it is
 * internal so no app can call it.
 */
export const forget = internalAction({
	args: { userId: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		while (true) {
			const rows: LogRow[] = await ctx.runQuery(internal.logs.ofUser, args);
			await dropAll(
				ctx,
				rows.map((r) => r._id),
			);
			if (rows.length < batch) break;
		}
		const { send } = r2();
		for (const key of await listKeys(send, prefixOf(args.userId))) {
			await send(`/${key}`, {
				method: "DELETE",
			});
		}
		return null;
	},
});

/** An account's logs still in Convex, newest first. */
export const recentFor = internalQuery({
	args: { userId: v.string() },
	returns: v.array(
		v.object({
			logId: v.id("logs"),
			at: v.number(),
			threadId: v.string(),
			model: v.string(),
			inputTokens: v.number(),
			outputTokens: v.number(),
		}),
	),
	handler: async (ctx, args) => {
		const rows = await ctx.db
			.query("logs")
			.withIndex("by_user", (q) => q.eq("userId", args.userId))
			.order("desc")
			.take(100);
		return rows.map((r) => ({
			logId: r._id,
			at: r._creationTime,
			threadId: r.threadId,
			model: r.model,
			inputTokens: r.inputTokens,
			outputTokens: r.outputTokens,
		}));
	},
});

export const fileOf = internalQuery({
	args: { logId: v.id("logs") },
	returns: v.union(v.id("_storage"), v.null()),
	handler: async (ctx, args) => (await ctx.db.get(args.logId))?.file ?? null,
});
