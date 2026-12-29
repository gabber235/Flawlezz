// Sign in: a 6 digit email code, Apple and Google. No passwords and no guest accounts; the first
// sign in creates the account.

import { mcp } from "@better-auth/mcp";
import { createClient, type GenericCtx } from "@convex-dev/better-auth";
import { convex } from "@convex-dev/better-auth/plugins";
import { type BetterAuthOptions, betterAuth } from "better-auth";
import { APIError, createAuthMiddleware } from "better-auth/api";
import { bearer, emailOTP, jwt } from "better-auth/plugins";
import { ConvexError } from "convex/values";
import { components } from "./_generated/api.js";
import type { DataModel } from "./_generated/dataModel.js";
import { query } from "./_generated/server.js";
import authConfig from "./auth.config.ts";
import authSchema from "./betterAuth/schema.ts";
import { sendCode } from "./email.ts";
import { required } from "./env.ts";
import { webOrigins } from "./pages.ts";

export const authComponent = createClient<DataModel, typeof authSchema>(
	components.betterAuth,
	{ local: { schema: authSchema } },
);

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

type Settings = { secret: string; site: string };

/** The deployment's settings; a missing one fails loudly. */
const deployment = (): Settings => ({
	secret: required("BETTER_AUTH_SECRET"),
	site: required("CONVEX_SITE_URL"),
});

/**
 * Stand ins for code that reads the options only for their tables: the component's adapter,
 * when Convex loads it, and schema generation.
 */
export const tablesOnly: Settings = {
	secret: "tables-only",
	site: "http://127.0.0.1:3211",
};

/** The MCP server's address: the resource its OAuth tokens are bound to. */
export const mcpResource = (site = deployment().site) => `${site}/mcp`;

/**
 * Sends sign in codes and fails the request when one was not sent. Better Auth logs an error
 * from `sendVerificationOTP` and still answers success, so the hook after the endpoint reports
 * it. Holds one request's outcome: make one per request.
 */
function codeSender() {
	let failed = false;
	return {
		send: async ({ email, otp }: { email: string; otp: string }) => {
			try {
				await sendCode(email, otp);
			} catch (error) {
				failed = true;
				throw error;
			}
		},
		report: createAuthMiddleware(async () => {
			if (failed) {
				throw new APIError("BAD_GATEWAY", {
					code: "CODE_NOT_SENT",
					message: "The code could not be sent. Try again in a minute.",
				});
			}
		}),
	};
}

export const createAuthOptions = (
	ctx: GenericCtx<DataModel>,
	{ secret, site }: Settings = deployment(),
) => {
	const codes = codeSender();
	return {
		database: authComponent.adapter(ctx),
		secret,
		baseURL: site,
		// The app's own pages. Installed apps send no origin.
		trustedOrigins: webOrigins(),
		// The JWT plugin's own token route would hand session JWTs to the browser, signed with
		// the key that signs MCP access tokens; apps get Convex tokens from /convex/token.
		disabledPaths: ["/token"],
		socialProviders: socialProviders(),
		// Better Auth limits requests only in production by default, and in memory, which a
		// Convex function does not keep. On always, stored in the component's table, so code
		// requests (3 a minute) and sign in attempts stay limited.
		rateLimit: { enabled: true, storage: "database" },
		hooks: { after: codes.report },
		plugins: [
			emailOTP({
				otpLength: 6,
				storeOTP: "hashed",
				sendVerificationOTP: codes.send,
			}),
			// bearer() lets a native app keep its session token without cookies.
			bearer(),
			convex({ authConfig }),
			// Signs MCP access tokens. Its session JWT header stays off for the same reason as
			// the /token route above.
			jwt({ disableSettingJwtHeader: true }),
			// The MCP server's OAuth 2.1 provider. Clients register themselves (dynamic client
			// registration), so anyone can register one; only an admin who signs in and
			// approves gets a token, and the MCP server checks every call's user is an admin.
			mcp({
				resource: mcpResource(site),
				loginPage: `${site}/mcp/sign-in`,
				consentPage: `${site}/mcp/consent`,
				allowDynamicClientRegistration: true,
				allowUnauthenticatedClientRegistration: true,
				// MCP clients on a computer register an http://localhost callback without saying
				// they are native apps; a loopback callback makes them one.
				clientRegistrationDefaultApplicationType: "infer",
				refreshTokenReuseInterval: 0,
			}),
		],
	} satisfies BetterAuthOptions;
};

export const createAuth = (ctx: GenericCtx<DataModel>) =>
	betterAuth(createAuthOptions(ctx));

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
