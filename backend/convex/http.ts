import { oauthProviderAuthServerMetadata } from "@better-auth/oauth-provider";
import { httpRouter } from "convex/server";
import { type ActionCtx, httpAction } from "./_generated/server.js";
import { createAuth } from "./auth.ts";
import { hearing } from "./hearing.ts";
import { endpoint } from "./mcp.ts";
import { consent, signIn } from "./mcpPages.ts";
import { appRoute, beforehand, forPages } from "./pages.ts";
import { upload as picture } from "./pictures.ts";
import { upload as recording } from "./recordings.ts";

// Better Auth's routes, as the component registers them, except that each request carries
// the caller's IP. Better Auth limits requests per IP from `x-forwarded-for`, which a Convex
// HTTP action does not get; without it every caller shares one bucket, so 3 code requests a
// minute would be the limit for everyone together.
const handleAuth = async (ctx: ActionCtx, request: Request) => {
	const { ip } = await ctx.meta.getRequestMetadata();
	const headers = new Headers(request.headers);
	headers.delete("x-forwarded-for");
	if (ip) {
		headers.set("x-forwarded-for", ip);
	}
	return createAuth(ctx).handler(new Request(request, { headers }));
};
const auth = forPages(handleAuth);

// OAuth discovery for MCP clients, at the site's root: the MCP resource's metadata (RFC 9728),
// which Better Auth serves, and the authorization server's (RFC 8414) for the issuer /api/auth.
const discovery = httpAction(async (ctx, request) => {
	const path = new URL(request.url).pathname;
	if (path.startsWith("/.well-known/oauth-authorization-server")) {
		return oauthProviderAuthServerMetadata(createAuth(ctx))(request);
	}
	return handleAuth(ctx, request);
});

const http = httpRouter();
for (const method of ["GET", "POST"] as const) {
	http.route({ pathPrefix: "/api/auth/", method, handler: auth });
}
http.route({
	pathPrefix: "/api/auth/",
	method: "OPTIONS",
	handler: beforehand,
});
http.route({ pathPrefix: "/.well-known/", method: "GET", handler: discovery });
for (const method of ["GET", "POST", "DELETE"] as const) {
	http.route({ path: "/mcp", method, handler: endpoint });
}
http.route({ path: "/mcp/sign-in", method: "GET", handler: signIn });
http.route({ path: "/mcp/consent", method: "GET", handler: consent });
appRoute(http, "/pictures", picture);
appRoute(http, "/recordings", recording);
appRoute(http, "/hearing", hearing);
export default http;
