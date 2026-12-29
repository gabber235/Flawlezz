// Flawlezz in a browser. A page may call these HTTP routes only from an address that
// WEB_ORIGINS names, such as https://learn.example.com, separated by commas. Installed apps are
// no pages, so none of this concerns them.

import type { HttpRouter } from "convex/server";
import { type ActionCtx, httpAction } from "./_generated/server.js";

/** The addresses the app is served from, or none. */
export const webOrigins = () =>
	(process.env.WEB_ORIGINS ?? "")
		.split(",")
		.map((origin) => origin.trim().replace(/\/$/, ""))
		.filter(Boolean);

export const refuse = (status: number, reason: string) =>
	Response.json({ error: reason }, { status });

type Handler = (ctx: ActionCtx, request: Request) => Promise<Response>;

/** What lets the page at `request`'s origin read the answer. Nothing for any other page. */
function allowed(request: Request): Record<string, string> {
	const origin = request.headers.get("origin");
	return origin && webOrigins().includes(origin)
		? {
				"Access-Control-Allow-Origin": origin,
				// Sign in answers with the session in this header.
				"Access-Control-Expose-Headers": "set-auth-token",
			}
		: {};
}

/** `handler`, readable by the app's own pages, also when it refuses. */
export const forPages = (handler: Handler) =>
	httpAction(async (ctx, request) => {
		const response = await handler(ctx, request);
		const headers = new Headers(response.headers);
		for (const [name, value] of Object.entries(allowed(request))) {
			headers.set(name, value);
		}
		headers.append("Vary", "Origin");
		return new Response(response.body, { status: response.status, headers });
	});

/** Answers what a browser asks before it lets a page call one of these routes. */
export const beforehand = httpAction(async (_ctx, request) => {
	return new Response(null, {
		status: 204,
		headers: {
			...allowed(request),
			"Access-Control-Allow-Methods": "GET, POST",
			"Access-Control-Allow-Headers": "Authorization, Content-Type",
			"Access-Control-Max-Age": "86400",
			Vary: "Origin",
		},
	});
});

/** A route that takes a file or sound from the app, wherever it runs. */
export function appRoute(http: HttpRouter, path: string, handler: Handler) {
	http.route({ path, method: "POST", handler: forPages(handler) });
	http.route({ path, method: "OPTIONS", handler: beforehand });
}
