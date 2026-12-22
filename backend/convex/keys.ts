// A learner's own model keys. An app can save, list and remove them; only the backend opens
// one, to call the model.

import { ConvexError, v } from "convex/values";
import { internal } from "./_generated/api.js";
import {
	type ActionCtx,
	action,
	type DatabaseReader,
	internalMutation,
	internalQuery,
	mutation,
	query,
} from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { required } from "./env.ts";
import { type Provider, provider } from "./schema.ts";
import { seal, unseal } from "./seal.ts";

export const keyRow = (db: DatabaseReader, userId: string, p: Provider) =>
	db
		.query("modelKeys")
		.withIndex("by_user_provider", (q) =>
			q.eq("userId", userId).eq("provider", p),
		)
		.unique();

/** What an app may show of a key: its last four characters. */
const hint = (key: string) => key.slice(-4);

/** Seals and saves a key, replacing the learner's earlier key for that provider. */
export const save = action({
	args: { provider, key: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const userId = await signedIn(ctx);
		const key = args.key.trim();
		if (key.length < 8 || key.length > 512 || /\s/.test(key)) {
			throw new ConvexError("That does not look like an API key");
		}
		// Sealing runs in an action: mutations get seeded randomness, and the nonce must be
		// truly random.
		const sealed = await seal(
			required("KEYS_SECRET"),
			userId,
			args.provider,
			key,
		);
		await ctx.runMutation(internal.keys.store, {
			userId,
			provider: args.provider,
			sealed,
			hint: hint(key),
		});
		return null;
	},
});

export const store = internalMutation({
	args: { userId: v.string(), provider, sealed: v.string(), hint: v.string() },
	returns: v.null(),
	handler: async (ctx, args) => {
		const old = await keyRow(ctx.db, args.userId, args.provider);
		if (old) await ctx.db.replace(old._id, args);
		else await ctx.db.insert("modelKeys", args);
		return null;
	},
});

/** The learner's saved keys, as provider and last four characters only. */
export const list = query({
	args: {},
	returns: v.array(v.object({ provider, hint: v.string() })),
	handler: async (ctx) => {
		const userId = await signedIn(ctx);
		const rows = await ctx.db
			.query("modelKeys")
			.withIndex("by_user_provider", (q) => q.eq("userId", userId))
			.collect();
		return rows.map((r) => ({ provider: r.provider, hint: r.hint }));
	},
});

export const remove = mutation({
	args: { provider },
	returns: v.null(),
	handler: async (ctx, args) => {
		const row = await keyRow(ctx.db, await signedIn(ctx), args.provider);
		if (row) await ctx.db.delete(row._id);
		return null;
	},
});

export const sealed = internalQuery({
	args: { userId: v.string(), provider },
	returns: v.union(v.string(), v.null()),
	handler: async (ctx, args) =>
		(await keyRow(ctx.db, args.userId, args.provider))?.sealed ?? null,
});

/** Opens a learner's key for a model call, in an action. Never returned to an app. */
export async function openKey(
	ctx: Pick<ActionCtx, "runQuery">,
	userId: string,
	p: Provider,
): Promise<string | null> {
	const sealedKey = await ctx.runQuery(internal.keys.sealed, {
		userId,
		provider: p,
	});
	if (sealedKey === null) {
		return null;
	}
	return unseal(required("KEYS_SECRET"), userId, p, sealedKey);
}
