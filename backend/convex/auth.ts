// Sign in: a 6 digit email code, Apple and Google. No passwords and no guest accounts; the first
// sign in creates the account.

import { createClient, type GenericCtx } from "@convex-dev/better-auth";
import { convex } from "@convex-dev/better-auth/plugins";
import { betterAuth } from "better-auth";
import { bearer, emailOTP } from "better-auth/plugins";
import { ConvexError } from "convex/values";
import { components } from "./_generated/api.js";
import type { DataModel } from "./_generated/dataModel.js";
import { query } from "./_generated/server.js";
import authConfig from "./auth.config.ts";
import { sendCode } from "./email.ts";
import { required } from "./env.ts";

export const authComponent = createClient<DataModel>(components.betterAuth);

/** Comma separated client ids: the iOS bundle id, Android and web ids share one provider. */
const clientIds = (name: string) =>
	(process.env[name] ?? "")
		.split(",")
		.map((id) => id.trim())
		.filter(Boolean);

// Apple and Google turn on once their client ids are set on the deployment. The apps sign in
// natively and send the provider's id token, which needs only the client ids; the secrets are
// for a browser redirect flow.
function socialProviders() {
	const apple = clientIds("APPLE_CLIENT_IDS");
	const google = clientIds("GOOGLE_CLIENT_IDS");
	return {
		...(apple.length > 0 && {
			apple: {
				clientId: apple,
				clientSecret: process.env.APPLE_CLIENT_SECRET ?? "",
			},
		}),
		...(google.length > 0 && {
			google: {
				clientId: google,
				clientSecret: process.env.GOOGLE_CLIENT_SECRET ?? "",
			},
		}),
	};
}

export const createAuth = (ctx: GenericCtx<DataModel>) =>
	betterAuth({
		database: authComponent.adapter(ctx),
		secret: required("BETTER_AUTH_SECRET"),
		baseURL: required("CONVEX_SITE_URL"),
		socialProviders: socialProviders(),
		// Better Auth limits requests only in production by default, and in memory, which a
		// Convex function does not keep. On always, stored in the component's table, so code
		// requests (3 a minute) and sign in attempts stay limited.
		rateLimit: { enabled: true, storage: "database" },
		plugins: [
			emailOTP({
				otpLength: 6,
				storeOTP: "hashed",
				sendVerificationOTP: ({ email, otp }) => sendCode(email, otp),
			}),
			// bearer() lets a native app keep its session token without cookies.
			bearer(),
			convex({ authConfig }),
		],
	});

/** The signed in person, or null. */
export const me = query({
	args: {},
	handler: async (ctx) => {
		const user = await authComponent.safeGetAuthUser(ctx);
		return user ? { id: user._id, email: user.email, name: user.name } : null;
	},
});

/**
 * The signed in learner's id, or an error asking them to sign in. The session must still be
 * live: a Convex token outlives sign out by up to 15 minutes, the session does not.
 */
export async function signedIn(ctx: GenericCtx<DataModel>): Promise<string> {
	const user = await authComponent.safeGetAuthUser(ctx);
	if (!user) {
		throw new ConvexError("Sign in first");
	}
	return user._id;
}
