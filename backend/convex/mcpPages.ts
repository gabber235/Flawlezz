// The two pages an admin sees when an MCP client connects: sign in with an email code, then
// allow the client. Better Auth's OAuth provider sends the browser here with a signed copy of
// the client's request in the query; each page posts it back as `oauth_query`, and Better Auth
// answers with where the browser goes next.

import { httpAction } from "./_generated/server.js";

const style = `
:root { color-scheme: light dark; font-family: system-ui, sans-serif; }
body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: Canvas; color: CanvasText; }
main { width: min(360px, 90vw); display: grid; gap: 14px; }
h1 { font-size: 20px; margin: 0; }
p { margin: 0; line-height: 1.5; opacity: .8; }
input, button { font: inherit; padding: 10px 12px; border-radius: 8px; border: 1px solid #8886; }
button { cursor: pointer; background: #2f6fde; color: white; border: 0; }
button.quiet { background: transparent; color: inherit; border: 1px solid #8886; }
.row { display: flex; gap: 8px; } .row > * { flex: 1; }
#error { color: #d33; min-height: 1.5em; }
[hidden] { display: none; }`;

// Shared by both pages: post to Better Auth with the signed request, then follow its answer.
const script = `
const oauthQuery = location.search.slice(1);
const errorBox = document.getElementById("error");
async function post(path, body) {
	errorBox.textContent = "";
	const res = await fetch("/api/auth" + path, {
		method: "POST",
		credentials: "same-origin",
		headers: { "content-type": "application/json" },
		body: JSON.stringify({ ...body, oauth_query: oauthQuery }),
	});
	const data = await res.json().catch(() => ({}));
	if (!res.ok) {
		errorBox.textContent = data.message || data.error_description || "That did not work. Try again.";
		return null;
	}
	const next = data.url || data.redirect_uri || data.redirectURI;
	if (next) location.href = next;
	return data;
}`;

const page = (title: string, body: string, js: string) =>
	new Response(
		`<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>${title}</title><style>${style}</style></head><body><main>${body}<p id="error" role="alert"></p></main><script>${script}${js}</script></body></html>`,
		{
			headers: {
				"content-type": "text/html; charset=utf-8",
				"content-security-policy":
					"default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; form-action 'none'; frame-ancestors 'none'",
				"referrer-policy": "no-referrer",
			},
		},
	);

export const signIn = httpAction(async () =>
	page(
		"Sign in to Flawlezz",
		`<h1>Sign in to Flawlezz</h1>
<p>An app wants to connect to the Flawlezz admin tools. Sign in with your email first.</p>
<form id="ask"><div class="row"><input id="email" type="email" autocomplete="email" placeholder="you@example.com" required></div><button>Send me a code</button></form>
<form id="verify" hidden><p id="sent"></p><input id="code" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9]{6}" maxlength="6" placeholder="6 digit code" required><button>Sign in</button></form>`,
		`
const email = document.getElementById("email");
document.getElementById("ask").onsubmit = async (e) => {
	e.preventDefault();
	const res = await fetch("/api/auth/email-otp/send-verification-otp", {
		method: "POST",
		headers: { "content-type": "application/json" },
		body: JSON.stringify({ email: email.value, type: "sign-in" }),
	});
	if (!res.ok) { errorBox.textContent = "Could not send a code. Wait a minute and try again."; return; }
	document.getElementById("ask").hidden = true;
	document.getElementById("verify").hidden = false;
	document.getElementById("sent").textContent = "We sent a code to " + email.value + ".";
	document.getElementById("code").focus();
};
document.getElementById("verify").onsubmit = async (e) => {
	e.preventDefault();
	await post("/sign-in/email-otp", { email: email.value, otp: document.getElementById("code").value });
};`,
	),
);

export const consent = httpAction(async (_ctx, request) => {
	const client = new URL(request.url).searchParams.get("client_id") ?? "";
	return page(
		"Allow access",
		`<h1>Allow this app?</h1>
<p>An MCP client wants to use the Flawlezz admin tools as you: invites, trials, budgets, usage and lesson logs. Every call is recorded. Allow it only if you just started connecting it.</p>
<p>Client: <code id="client"></code></p>
<div class="row"><button class="quiet" id="deny">Deny</button><button id="allow">Allow</button></div>`,
		`
document.getElementById("client").textContent = ${JSON.stringify(client).replaceAll("<", "\\u003c")};
document.getElementById("allow").onclick = () => post("/oauth2/consent", { accept: true });
document.getElementById("deny").onclick = () => post("/oauth2/consent", { accept: false });`,
	);
});
