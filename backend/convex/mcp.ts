// The MCP server for running Flawlezz: invites, trials, budgets, usage and reading lesson
// logs. An MCP client signs in with a Flawlezz account over OAuth (the mcp() plugin in
// auth.ts); only admins (admin.ts) get tools, and every call is recorded with who made it. It
// never sees stored keys and cannot delete accounts.

import { requireMcpAuth } from "@better-auth/mcp";
import { listUIMessages } from "@convex-dev/agent";
import {
	type CallToolResult,
	createMcpHandler,
	McpServer,
} from "@modelcontextprotocol/server";
import { z } from "zod";
import { components, internal } from "./_generated/api.js";
import type { Id } from "./_generated/dataModel.js";
import { type ActionCtx, httpAction } from "./_generated/server.js";
import { createAuth, mcpResource } from "./auth.ts";
import { listKeys, prefixOf, r2 } from "./logs.ts";

type Admin = { userId: string; email: string };
const day = 24 * 60 * 60 * 1000;
const maxText = 100_000;

const json = (value: unknown) =>
	JSON.stringify(value, null, 2).slice(0, maxText);

const isoDates = <T extends Record<string, unknown>>(row: T) =>
	Object.fromEntries(
		Object.entries(row).map(([k, value]) =>
			/(At|endsAt)$/.test(k) && typeof value === "number"
				? [k, new Date(value).toISOString()]
				: [k, value],
		),
	);

async function withEmails<T extends { userId: string }>(
	ctx: ActionCtx,
	rows: T[],
): Promise<(T & { email: string | null })[]> {
	const emails: Record<string, string> = await ctx.runQuery(
		internal.admin.emailsOf,
		{ userIds: rows.map((r) => r.userId) },
	);
	return rows.map((r) => ({ ...r, email: emails[r.userId] ?? null }));
}

function adminServer(ctx: ActionCtx, admin: Admin): McpServer {
	const server = new McpServer({ name: "flawlezz-admin", version: "1.0.0" });

	// Every tool runs through here, so every call is recorded with who made it.
	const tool = <S extends z.ZodObject>(
		name: string,
		description: string,
		inputSchema: S,
		run: (args: z.infer<S>) => Promise<unknown>,
	) => {
		// The schema is widened to a plain object so the SDK can type the callback; run() keeps the precise type.
		const schema: z.ZodObject = inputSchema;
		const callback = async (
			args: Record<string, unknown>,
		): Promise<CallToolResult> => {
			const started = Date.now();
			try {
				const result = await run(args as z.infer<S>);
				await ctx.runMutation(internal.admin.recordCall, {
					...admin,
					tool: name,
					args: JSON.stringify(args).slice(0, 2000),
					ok: true,
					ms: Date.now() - started,
				});
				return {
					content: [
						{
							type: "text" as const,
							text: typeof result === "string" ? result : json(result),
						},
					],
				};
			} catch (error) {
				const message = error instanceof Error ? error.message : String(error);
				await ctx.runMutation(internal.admin.recordCall, {
					...admin,
					tool: name,
					args: JSON.stringify(args).slice(0, 2000),
					ok: false,
					error: message.slice(0, 500),
					ms: Date.now() - started,
				});
				return {
					content: [{ type: "text" as const, text: message }],
					isError: true,
				};
			}
		};
		server.registerTool(name, { description, inputSchema: schema }, callback);
	};

	tool(
		"create_invite",
		"Create a single-use invite. Specify days for a one-time trial or renewal=weekly for a fresh budget every seven days from redemption until ended. Unused credit expires. The code is shown once.",
		z.object({
			budgetUsd: z
				.number()
				.positive()
				.max(500)
				.describe("US dollars per week or per one-time trial"),
			renewal: z.literal("weekly").optional(),
			days: z
				.number()
				.int()
				.min(1)
				.max(365)
				.optional()
				.describe("Required for one-time trials. Omit for weekly allowances."),
			note: z
				.string()
				.optional()
				.describe("Who it is for, for your own records"),
		}),
		async (args) =>
			ctx.runAction(internal.trials.createInvite, {
				...args,
				createdBy: admin.email,
			}),
	);

	tool(
		"list_invites",
		"The latest 200 invites: budget, length, note and whether each is open, redeemed or revoked.",
		z.object({}),
		async () => {
			const invites = await ctx.runQuery(internal.trials.listInvites, {});
			const redeemed = await withEmails(
				ctx,
				invites.map((i) => ({ ...i, userId: i.redeemedBy ?? "" })),
			);
			return redeemed.map(({ userId: _, redeemedBy: __, email, ...i }) =>
				isoDates({ ...i, redeemedBy: email }),
			);
		},
	);

	tool(
		"revoke_invite",
		"Revoke an invite that was not redeemed yet.",
		z.object({ inviteId: z.string() }),
		async ({ inviteId }) =>
			ctx.runMutation(internal.trials.revokeInvite, {
				inviteId: inviteId as Id<"invites">,
			}),
	);

	tool(
		"list_trials",
		"The latest 200 trials. For weekly allowances, spend is this week's usage and endsAt is the next refill unless cancelled.",
		z.object({}),
		async () =>
			(
				await withEmails(
					ctx,
					await ctx.runQuery(internal.trials.listTrials, {}),
				)
			).map(isoDates),
	);

	tool(
		"change_trial",
		"Set the budget without clearing spend, extend a one-time trial, or end access and all refills immediately. To convert a current trial to an ongoing allowance, explicitly set renewal=weekly and budgetUsd. Refills follow the original redemption time.",
		z.object({
			trialId: z.string(),
			budgetUsd: z.number().optional(),
			renewal: z.literal("weekly").optional(),
			extendDays: z.number().int().optional(),
			end: z.boolean().optional(),
		}),
		async ({ trialId, ...change }) =>
			ctx.runMutation(internal.trials.changeTrial, {
				trialId: trialId as Id<"trials">,
				...change,
			}),
	);

	tool(
		"usage",
		"Model usage over the last days, per learner and model: calls, tokens and known cost. Cost is known for OpenRouter and trial calls.",
		z.object({
			days: z.number().int().describe("How many days back, 1 to 365"),
			email: z.string().optional().describe("Only this learner"),
		}),
		async ({ days, email }) => {
			const since = Date.now() - Math.min(Math.max(days, 1), 365) * day;
			const userId = email
				? (await ctx.runQuery(internal.admin.learner, { email }))?.userId
				: undefined;
			if (email && !userId) return `No account for ${email}`;
			return withEmails(
				ctx,
				await ctx.runQuery(internal.usage.summary, {
					since,
					...(userId ? { userId } : {}),
				}),
			);
		},
	);

	tool(
		"find_learner",
		"A learner by email: account, whether they keep logs, their latest trial and lessons.",
		z.object({ email: z.string() }),
		async ({ email }) => {
			const found = await ctx.runQuery(internal.admin.learner, { email });
			if (!found) return `No account for ${email}`;
			return {
				...isoDates(found),
				trial: found.trial && isoDates(found.trial),
				lessons: found.lessons.map(isoDates),
			};
		},
	);

	tool(
		"read_lesson",
		"The messages of one lesson, oldest first. Only for learners who keep logs.",
		z.object({ threadId: z.string() }),
		async ({ threadId }) => {
			const access = await ctx.runQuery(internal.admin.lessonAccess, {
				threadId,
			});
			if (!access) return "No such lesson";
			if (!access.logsKept) return "This learner opted out of logs";
			const { page } = await listUIMessages(ctx, components.agent, {
				threadId,
				paginationOpts: { numItems: 200, cursor: null },
			});
			return page.map((m) => ({
				at: new Date(m._creationTime).toISOString(),
				role: m.role,
				status: m.status,
				text: m.text,
			}));
		},
	);

	tool(
		"list_logs",
		"A learner's model call logs: the recent ones still in Convex and the archived ones in R2.",
		z.object({ email: z.string() }),
		async ({ email }) => {
			const found = await ctx.runQuery(internal.admin.learner, { email });
			if (!found) return `No account for ${email}`;
			if (!found.logsKept) return "This learner opted out of logs";
			const recent = await ctx.runQuery(internal.logs.recentFor, {
				userId: found.userId,
			});
			const archived = process.env.R2_BUCKET
				? await listKeys(r2().send, prefixOf(found.userId))
				: [];
			return { recent: recent.map(isoDates), archived };
		},
	);

	tool(
		"read_log",
		"One model call as sent and received: a recent log by logId, or an archived one by its R2 key.",
		z.object({
			logId: z.string().optional(),
			archiveKey: z.string().optional(),
		}),
		async ({ logId, archiveKey }) => {
			if (logId) {
				const file = await ctx.runQuery(internal.logs.fileOf, {
					logId: logId as Id<"logs">,
				});
				const blob = file && (await ctx.storage.get(file));
				return blob ? (await blob.text()).slice(0, maxText) : "No such log";
			}
			if (
				archiveKey &&
				/^logs\/[a-z0-9]+\/[\d-]+\/[a-z0-9]+\.json$/.test(archiveKey)
			) {
				const res = await r2().send(`/${archiveKey}`);
				return (await res.text()).slice(0, maxText);
			}
			return "Give a logId or an archive key from list_logs";
		},
	);

	return server;
}

/** The MCP endpoint. A request needs an access token for this resource from an admin. */
export const endpoint = httpAction(async (ctx, request) => {
	const guarded = requireMcpAuth(
		createAuth(ctx),
		async (req, claims) => {
			const userId = String(claims.sub ?? "");
			const admin: { email: string } | null = await ctx.runQuery(
				internal.admin.adminFor,
				{ userId },
			);
			if (!admin) {
				return Response.json(
					{ error: "This MCP server is for Flawlezz admins only" },
					{ status: 403 },
				);
			}
			const handler = createMcpHandler(() =>
				adminServer(ctx, { userId, email: admin.email }),
			);
			return handler.fetch(req);
		},
		{ resource: mcpResource() },
	);
	return guarded(request);
});
