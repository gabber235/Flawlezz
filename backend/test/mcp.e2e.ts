// End to end against a running local deployment: an MCP client registers itself, an admin
// signs in and approves on our pages, the client trades the code for a token and calls the
// admin tools; a learner who is not an admin gets refused. Start the deployment with
// `bunx convex dev --tail-logs always > LOG`, AUTH_LOG_CODES=1 and
// ADMIN_EMAILS=mcp-admin@example.test, then: bun test/mcp.e2e.ts LOG

const site = "http://127.0.0.1:3211";
const redirectUri = "http://127.0.0.1:9/callback";
const resource = `${site}/mcp`;
const log = Bun.argv[2] ?? "";
if (!log) throw new Error("Pass the path of the convex dev log");

/** Prints a step and stops the run when it is not what should happen. */
function step(name: string, value: unknown, expected: unknown) {
	const ok = JSON.stringify(value) === JSON.stringify(expected);
	console.log(`${ok ? "ok  " : "FAIL"} ${name}: ${JSON.stringify(value)}`);
	if (!ok) throw new Error(`${name}: expected ${JSON.stringify(expected)}`);
}

/** The code sent after the log had `from` characters; the admin signs in on every run. */
async function codeFor(email: string, from: number): Promise<string> {
	for (let i = 0; i < 50; i++) {
		const match = (await Bun.file(log).text())
			.slice(from)
			.match(new RegExp(`sign in code for ${email}: (\\d{6})`));
		if (match?.[1]) return match[1];
		await Bun.sleep(100);
	}
	throw new Error("No code in the log");
}

const base64url = (bytes: Uint8Array) =>
	btoa(String.fromCharCode(...bytes))
		.replaceAll("+", "-")
		.replaceAll("/", "_")
		.replace(/[=]+$/, "");

/** A browser's view of the site: it keeps the cookies the site sets. */
function browser() {
	const jar = new Map<string, string>();
	return async (url: string, init: RequestInit = {}) => {
		const res = await fetch(url, {
			...init,
			redirect: "manual",
			headers: {
				...init.headers,
				cookie: [...jar].map(([k, v]) => `${k}=${v}`).join("; "),
			},
		});
		for (const cookie of res.headers.getSetCookie()) {
			const [pair = ""] = cookie.split(";");
			const at = pair.indexOf("=");
			jar.set(pair.slice(0, at), pair.slice(at + 1));
		}
		return res;
	};
}

/** Runs the whole OAuth flow as the given account and returns an access token. */
async function tokenFor(email: string): Promise<string> {
	const register = await fetch(`${site}/api/auth/oauth2/register`, {
		method: "POST",
		headers: { "content-type": "application/json" },
		body: JSON.stringify({
			client_name: "e2e client",
			redirect_uris: [redirectUri],
			token_endpoint_auth_method: "none",
			grant_types: ["authorization_code", "refresh_token"],
			response_types: ["code"],
		}),
	});
	const client = (await register.json()) as { client_id: string };
	step("client registers itself", register.status, 201);

	const verifier = base64url(crypto.getRandomValues(new Uint8Array(32)));
	const challenge = base64url(
		new Uint8Array(
			await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier)),
		),
	);
	const state = crypto.randomUUID();
	const authorize = new URL(`${site}/api/auth/oauth2/authorize`);
	for (const [k, v] of Object.entries({
		response_type: "code",
		client_id: client.client_id,
		redirect_uri: redirectUri,
		scope: "openid email offline_access",
		state,
		code_challenge: challenge,
		code_challenge_method: "S256",
		resource,
	})) {
		authorize.searchParams.set(k, v);
	}

	const go = browser();
	const toSignIn = await go(authorize.href);
	const signInUrl = new URL(toSignIn.headers.get("location") ?? "", site);
	step(
		"authorize sends to our sign in page",
		signInUrl.pathname,
		"/mcp/sign-in",
	);
	const page = await go(signInUrl.href);
	step("sign in page loads", page.status, 200);
	const oauthQuery = signInUrl.search.slice(1);

	const post = async (path: string, body: object) => {
		const res = await go(`${site}/api/auth${path}`, {
			method: "POST",
			headers: { "content-type": "application/json", origin: site },
			body: JSON.stringify({ ...body, oauth_query: oauthQuery }),
		});
		const data = (await res.json().catch(() => ({}))) as Record<string, string>;
		return { status: res.status, next: data.url ?? data.redirect_uri ?? "" };
	};

	const from = (await Bun.file(log).text()).length;
	await post("/email-otp/send-verification-otp", { email, type: "sign-in" });
	const otp = await codeFor(email, from);
	let { status, next } = await post("/sign-in/email-otp", { email, otp });
	step("sign in", status, 200);
	if (new URL(next, site).pathname === "/mcp/consent") {
		step(
			"consent page loads",
			(await go(new URL(next, site).href)).status,
			200,
		);
		({ status, next } = await post("/oauth2/consent", { accept: true }));
		step("approve", status, 200);
	}
	const back = new URL(next, site);
	step("back at the client", back.origin + back.pathname, redirectUri);
	step("state survives", back.searchParams.get("state"), state);

	const token = await fetch(`${site}/api/auth/oauth2/token`, {
		method: "POST",
		headers: { "content-type": "application/x-www-form-urlencoded" },
		body: new URLSearchParams({
			grant_type: "authorization_code",
			code: back.searchParams.get("code") ?? "",
			redirect_uri: redirectUri,
			client_id: client.client_id,
			code_verifier: verifier,
			resource,
		}),
	});
	const tokens = (await token.json()) as Record<string, string>;
	step("token exchange", token.status, 200);
	step("refresh token given", typeof tokens.refresh_token, "string");
	return tokens.access_token ?? "";
}

let id = 0;
async function rpc(token: string, method: string, params: object = {}) {
	const res = await fetch(`${site}/mcp`, {
		method: "POST",
		headers: {
			authorization: `Bearer ${token}`,
			"content-type": "application/json",
			accept: "application/json, text/event-stream",
			"mcp-protocol-version": "2025-11-25",
		},
		body: JSON.stringify({ jsonrpc: "2.0", id: ++id, method, params }),
	});
	const text = await res.text();
	const body = text.startsWith("{")
		? text
		: (text.match(/^data: (.*)$/m)?.[1] ?? "{}");
	return { status: res.status, body: JSON.parse(body) };
}

const call = async (token: string, name: string, args: object = {}) => {
	const { body } = await rpc(token, "tools/call", { name, arguments: args });
	return {
		isError: Boolean(body.result?.isError),
		text: String(body.result?.content?.[0]?.text ?? JSON.stringify(body)),
	};
};

const admin = await tokenFor("mcp-admin@example.test");
const init = await rpc(admin, "initialize", {
	protocolVersion: "2025-11-25",
	capabilities: {},
	clientInfo: { name: "e2e", version: "1" },
});
step("initialize", init.body.result?.serverInfo?.name, "flawlezz-admin");
const tools = await rpc(admin, "tools/list");
step(
	"tools",
	tools.body.result?.tools?.map((t: { name: string }) => t.name).sort(),
	[
		"change_trial",
		"create_invite",
		"find_learner",
		"list_invites",
		"list_logs",
		"list_trials",
		"read_lesson",
		"read_log",
		"revoke_invite",
		"usage",
	],
);

const created = await call(admin, "create_invite", {
	budgetUsd: 1,
	days: 1,
	note: "e2e",
});
const invite = JSON.parse(created.text) as { code: string; inviteId: string };
step("invite made", /^FLZ-/.test(invite.code), true);
const listed = JSON.parse((await call(admin, "list_invites")).text) as {
	inviteId: string;
	state: string;
	createdBy: string;
}[];
const mine = listed.find((i) => i.inviteId === invite.inviteId);
step(
	"invite listed as open, by the admin",
	[mine?.state, mine?.createdBy],
	["open", "mcp-admin@example.test"],
);
step(
	"invite revoked",
	(await call(admin, "revoke_invite", { inviteId: invite.inviteId })).isError,
	false,
);
const weekly = await call(admin, "create_invite", {
	budgetUsd: 5,
	renewal: "weekly",
});
step("weekly invite made without an expiry", weekly.isError, false);
const { inviteId } = JSON.parse(weekly.text) as { inviteId: string };
const allowances = JSON.parse((await call(admin, "list_invites")).text) as {
	inviteId: string;
	renewal?: string;
}[];
step(
	"weekly invite retains its cadence",
	allowances.find((i) => i.inviteId === inviteId)?.renewal,
	"weekly",
);
step(
	"weekly invite revoked before redemption",
	(await call(admin, "revoke_invite", { inviteId })).isError,
	false,
);
step(
	"weekly invite with a fixed duration refused",
	(
		await call(admin, "create_invite", {
			budgetUsd: 5,
			renewal: "weekly",
			days: 7,
		})
	).isError,
	true,
);
step(
	"bad archive key refused",
	(await call(admin, "read_log", { archiveKey: "../secrets" })).text,
	"Give a logId or an archive key from list_logs",
);
step(
	"unknown learner",
	(await call(admin, "find_learner", { email: "nobody@example.test" })).text,
	"No account for nobody@example.test",
);
step(
	"bad input is an error",
	(await call(admin, "create_invite", { budgetUsd: "lots" })).isError,
	true,
);

const learner = await tokenFor(`learner${Date.now()}@example.test`);
step("a learner is refused", (await rpc(learner, "tools/list")).status, 403);
step("no token is refused", (await rpc("", "tools/list")).status, 401);
step(
	"a made up token is refused",
	(await rpc("abc.def.ghi", "tools/list")).status,
	401,
);
console.log("done");

export {};
