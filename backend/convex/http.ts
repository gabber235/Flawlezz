import { httpRouter } from "convex/server";
import { httpAction } from "./_generated/server.js";
import { createAuth } from "./auth.ts";

// Better Auth's routes, as the component registers them, except that each request carries
// the caller's IP. Better Auth limits requests per IP from `x-forwarded-for`, which a Convex
// HTTP action does not get; without it every caller shares one bucket, so 3 code requests a
// minute would be the limit for everyone together.
const auth = httpAction(async (ctx, request) => {
	const { ip } = await ctx.meta.getRequestMetadata();
	const headers = new Headers(request.headers);
	headers.delete("x-forwarded-for");
	if (ip) {
		headers.set("x-forwarded-for", ip);
	}
	return createAuth(ctx).handler(new Request(request, { headers }));
});

const http = httpRouter();
for (const method of ["GET", "POST"] as const) {
	http.route({ pathPrefix: "/api/auth/", method, handler: auth });
}
export default http;
