// Gives a dev deployment the settings it needs to sign in and seal keys, without touching any
// that are already set. Dry run by default; `--apply` sets them.
//
//   bun scripts/dev-setup.ts           # show what would be set
//   bun scripts/dev-setup.ts --apply   # set it
//
// It sets only what is absent:
// - BETTER_AUTH_SECRET and KEYS_SECRET, as fresh random values. KEYS_SECRET seals every saved
//   model key, so it is never replaced: a new one would make the saved keys unreadable.
// - AUTH_LOG_CODES=1 when no Resend key is set, so sign in codes go to the deployment's log
//   and no email is sent.
// Everything else (R2, the hosted trial key, admin emails, Apple and Google) is reported, not
// set: each needs a decision or a secret only the developer has. No value is ever printed.
import {
	chmodSync,
	mkdtempSync,
	rmdirSync,
	unlinkSync,
	writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { convex, resolveTarget, settingNames } from "./target.ts";

const apply = Bun.argv.includes("--apply");
const target = resolveTarget();
const names = await settingNames(target);

const random = () =>
	Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString("base64");

const plan: Record<string, { value: string; why: string }> = {};
if (!names.has("BETTER_AUTH_SECRET")) {
	plan.BETTER_AUTH_SECRET = { value: random(), why: "random, signs sessions" };
}
if (!names.has("KEYS_SECRET")) {
	plan.KEYS_SECRET = { value: random(), why: "random, seals own model keys" };
}
if (!(names.has("RESEND_API_KEY") || names.has("AUTH_LOG_CODES"))) {
	plan.AUTH_LOG_CODES = {
		value: "1",
		why: "sign in codes go to the log, no email",
	};
}

console.log(`Deployment: ${target.name} (${target.kind})`);
for (const name of names) console.log(`  kept  ${name}`);
for (const [name, { why }] of Object.entries(plan)) {
	console.log(`  ${apply ? "set " : "would set"} ${name} (${why})`);
}

const left = [
	["R2_ENDPOINT", "the log archive; use a dev bucket, not production's"],
	["HOSTED_OPENROUTER_API_KEY", "trial lessons on our key"],
	["ADMIN_EMAILS", "who the MCP server serves"],
	["APPLE_CLIENT_IDS", "Apple sign in"],
	["GOOGLE_CLIENT_IDS", "Google sign in"],
].filter(([name]) => !names.has(name as string));
for (const [name, why] of left) console.log(`  not set ${name} (${why})`);

if (Object.keys(plan).length === 0) {
	console.log("Nothing to set.");
} else if (apply) {
	// Through a file only this user can read, so no value shows in the process list.
	const dir = mkdtempSync(join(tmpdir(), "flawlezz-dev-setup-"));
	const file = join(dir, "settings.env");
	writeFileSync(
		file,
		Object.entries(plan)
			.map(([name, { value }]) => `${name}=${value}\n`)
			.join(""),
		{ mode: 0o600 },
	);
	chmodSync(file, 0o600);
	try {
		await convex(target, ["env", "set", "--from-file", file]);
	} finally {
		unlinkSync(file);
		rmdirSync(dir);
	}
	const after = await settingNames(target);
	const missing = Object.keys(plan).filter((name) => !after.has(name));
	if (missing.length > 0) {
		throw new Error(`Not set after --apply: ${missing.join(", ")}`);
	}
	console.log("Set.");
} else {
	console.log("Dry run. Run again with --apply to set these.");
}
