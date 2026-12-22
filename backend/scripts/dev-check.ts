// Checks that a dev deployment is set up and answers, without spending money or sending mail.
//
//   bun scripts/dev-check.ts            # settings, HTTP routes, and sign in when codes go to the log
//   bun scripts/dev-check.ts --no-sign-in
//
// 1. Settings: the required ones are set, each optional group is whole, and there is an email
//    sender (Resend on the cloud; AUTH_LOG_CODES there fails). Names only.
// 2. HTTP: Better Auth answers, MCP discovery names the right issuer, /mcp refuses a caller
//    without a token, and a signed out client gets no user.
// 3. Sign in (only on a local deployment with AUTH_LOG_CODES=1 and no Resend key, so no email
//    goes out and no code reaches a cloud log): runs test/sign-in.e2e.ts, reading the code
//    from `convex logs`. It makes a throwaway
//    @example.test account. Sign in is rate limited per IP, so wait a minute between runs.
// No model is called: lesson turns cost money and are checked with test/lesson.e2e.ts.
import { join } from "node:path";
import process from "node:process";
import { ConvexHttpClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";
import {
	backendDir,
	cliEnvironment,
	emailSender,
	resolveTarget,
	settingNames,
} from "./target.ts";

const target = resolveTarget();
let failed = 0;
function check(name: string, ok: boolean, detail = "") {
	console.log(`${ok ? "ok  " : "FAIL"} ${name}${detail ? `: ${detail}` : ""}`);
	if (!ok) failed++;
}
const note = (name: string, detail: string) =>
	console.log(`--   ${name}: ${detail}`);

console.log(`Deployment: ${target.name} (${target.kind}) ${target.site}`);

// 1. Settings
const names = await settingNames(target);
for (const name of ["BETTER_AUTH_SECRET", "KEYS_SECRET"]) {
	check(`${name} set`, names.has(name));
}
const email = emailSender(target.kind, names);
check(
	"email sender",
	!email.problem,
	email.problem ??
		(email.sender === "resend" ? "Resend (real email)" : "codes in the log"),
);
const groups: Record<string, string[]> = {
	"log archive": [
		"R2_ENDPOINT",
		"R2_BUCKET",
		"R2_ACCESS_KEY_ID",
		"R2_SECRET_ACCESS_KEY",
	],
	"Resend email": ["RESEND_API_KEY", "AUTH_EMAIL_FROM"],
};
for (const [group, members] of Object.entries(groups)) {
	const set = members.filter((name) => names.has(name));
	if (set.length === 0) note(group, "not set");
	else check(`${group} whole`, set.length === members.length, set.join(", "));
}
for (const [name, what] of [
	["HOSTED_OPENROUTER_API_KEY", "trials"],
	["ADMIN_EMAILS", "MCP admins"],
	["APPLE_CLIENT_IDS", "Apple sign in"],
	["GOOGLE_CLIENT_IDS", "Google sign in"],
	["TUTOR_SCRIPT", "scripted tutor"],
]) {
	note(`${name} (${what})`, names.has(name as string) ? "set" : "not set");
}

// 2. HTTP
const ok = await fetch(`${target.site}/api/auth/ok`);
check("Better Auth answers", ok.status === 200, String(ok.status));
const metadata = await fetch(
	`${target.site}/.well-known/oauth-authorization-server/api/auth`,
);
const issuer = metadata.ok
	? ((await metadata.json()) as { issuer?: string }).issuer
	: undefined;
check(
	"MCP discovery names this site",
	issuer === `${target.site}/api/auth`,
	issuer ?? String(metadata.status),
);
const mcp = await fetch(`${target.site}/mcp`, {
	method: "POST",
	headers: { "Content-Type": "application/json" },
	body: JSON.stringify({ jsonrpc: "2.0", id: 1, method: "tools/list" }),
});
check("/mcp refuses without a token", mcp.status === 401, String(mcp.status));
const me = await new ConvexHttpClient(target.url).query(api.auth.me, {});
check("signed out client has no user", me === null, JSON.stringify(me));

// 3. Sign in
if (Bun.argv.includes("--no-sign-in")) {
	note("sign in", "skipped (--no-sign-in)");
} else if (target.kind === "local" && email.sender === "log") {
	const log = join(
		Bun.env.TMPDIR ?? "/tmp",
		`flawlezz-dev-check-${Date.now()}.log`,
	);
	const tail = Bun.spawn(["bunx", "convex", "logs", ...target.cliArgs], {
		cwd: backendDir,
		env: cliEnvironment(process.env, target),
		stdout: Bun.file(log),
		stderr: "ignore",
	});
	await Bun.sleep(3000); // let the log stream connect before the code is sent
	const run = Bun.spawn(["bun", "test/sign-in.e2e.ts", log], {
		cwd: backendDir,
		env: {
			...process.env,
			CONVEX_URL: target.url,
			CONVEX_SITE_URL: target.site,
		},
		stdout: "inherit",
		stderr: "inherit",
	});
	const code = await run.exited;
	tail.kill();
	await tail.exited;
	await Bun.file(log).delete();
	check("sign in end to end", code === 0);
} else {
	note(
		"sign in",
		target.kind === "local"
			? "skipped: codes would go out as real email"
			: "skipped: a cloud deployment never logs codes, and real email is not sent",
	);
}

if (failed > 0) {
	console.log(`${failed} check(s) failed`);
	process.exit(1);
}
console.log("All checks passed");
