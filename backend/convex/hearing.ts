// Writing down speech while the learner talks, for a device that cannot do it itself, such as a
// browser. It serves what happens live: the words on screen and anything that follows along. The
// tutor hears the recording itself (convex/recordings.ts). Nothing sent here is kept.

import { ConvexError, v } from "convex/values";
import { internal } from "./_generated/api.js";
import { type ActionCtx, internalQuery, query } from "./_generated/server.js";
import { signedIn } from "./auth.ts";
import { payerFor } from "./conversations.ts";
import { required } from "./env.ts";
import { openKey } from "./keys.ts";
import { hears, transcribers, tutorModelId } from "./models.ts";
import { refuse } from "./pages.ts";
import { recordingType } from "./recordings.ts";
import { type Provider, provider } from "./schema.ts";
import { scriptedHeard } from "./scripted.ts";

/** Over half a minute of sound. The app sends the unfinished part of a turn, again and again. */
const mostBytes = 1536 * 1024;
// 16 bit mono at 16 kHz, and what a minute of it cost when this was written.
const bytesPerMinute = 60 * 16_000 * 2;
const usdPerMinute = 0.001;
const patience = 15_000;

const payer = v.union(provider, v.literal("trial"));
type Payer = typeof payer.type;
const payers: readonly string[] = [
	"trial",
	"anthropic",
	"openai",
	"google",
	"openrouter",
] satisfies Payer[];
const isPayer = (name: string | null): name is Payer =>
	name !== null && payers.includes(name);

const runsOn = (chosen: Payer): Provider =>
	chosen === "trial" ? "openrouter" : chosen;

/**
 * What happens to a learner's voice with the model they chose: whether the tutor `hears` it, so
 * the app sends a recording along, and whether it can be `written` down online while they speak.
 */
export const about = query({
	args: { payer },
	returns: v.object({ hears: v.boolean(), written: v.boolean() }),
	handler: async (ctx, args) => {
		await signedIn(ctx);
		return {
			hears: hears(
				tutorModelId({
					provider: runsOn(args.payer),
					trial: args.payer === "trial",
				}),
			),
			written: runsOn(args.payer) in transcribers,
		};
	},
});

export const paidBy = internalQuery({
	args: { userId: v.string(), payer },
	returns: v.object({ provider, trial: v.boolean() }),
	handler: (ctx, args) => payerFor(ctx.db, args.userId, args.payer),
});

/**
 * POST /hearing?payer=<a provider or "trial"> with a short piece of WAV and the app's Convex
 * token: answers `{ text }`, what was said in it, in whatever language that was.
 */
export async function hearing(
	ctx: ActionCtx,
	request: Request,
): Promise<Response> {
	let userId: string;
	try {
		userId = await signedIn(ctx);
	} catch {
		return refuse(401, "Sign in first");
	}
	const chosen = new URL(request.url).searchParams.get("payer");
	if (!isPayer(chosen)) return refuse(400, "Say who pays");
	if (Number(request.headers.get("content-length")) > mostBytes) {
		return refuse(413, "This piece is too long");
	}
	const wav = new Uint8Array(await request.arrayBuffer());
	if (wav.byteLength > mostBytes) return refuse(413, "This piece is too long");
	if (recordingType(wav) !== "audio/wav") {
		return refuse(415, "This is not a recording");
	}
	let paid: { provider: Provider; trial: boolean };
	try {
		paid = await ctx.runQuery(internal.hearing.paidBy, {
			userId,
			payer: chosen,
		});
	} catch (error) {
		if (error instanceof ConvexError) return refuse(402, String(error.data));
		throw error;
	}
	if (process.env.TUTOR_SCRIPT === "1") {
		return Response.json({ text: scriptedHeard(wav) });
	}
	const transcribe = transcribers[paid.provider];
	const key = paid.trial
		? required("HOSTED_OPENROUTER_API_KEY")
		: await openKey(ctx, userId, paid.provider);
	if (!(transcribe && key)) return refuse(409, "This model cannot write along");
	try {
		const written = await transcribe(key, wav, AbortSignal.timeout(patience));
		const { text, model } = written;
		// Hosted credit pays for every piece, also one without a reported cost.
		const costUsd =
			written.costUsd ??
			(paid.trial
				? (wav.byteLength / bytesPerMinute) * usdPerMinute
				: undefined);
		await ctx.runMutation(internal.usage.record, {
			userId,
			kind: "speech",
			provider: paid.provider,
			model,
			inputTokens: 0,
			outputTokens: 0,
			...(costUsd === undefined ? {} : { costUsd }),
			trial: paid.trial,
		});
		return Response.json({ text });
	} catch (error) {
		console.error("Could not write down speech", error);
		return refuse(502, "Speech could not be written down");
	}
}
