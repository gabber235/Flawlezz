// Which deployment the dev scripts talk to, and the guard that keeps them off production.
//
// A target comes from CONVEX_DEPLOY_KEY when it is set, otherwise from backend/.env.local,
// which `bunx convex dev` writes. Only a local deployment or a Convex Cloud *dev* deployment
// is accepted, and the CLI is pinned to it:
// - Every Convex selection variable in the caller's environment (CONVEX_DEPLOYMENT, a deploy
//   key, self-hosted settings) is dropped before the CLI runs, so none can redirect it.
// - A cloud target from .env.local passes `--deployment <name>`; a deploy key names its own.
// - A self-hosted setting in .env.local stops the script: the CLI would follow it.
// - A local target's URLs must be loopback; a cloud target's must be that deployment's own
//   `<name>[.<region>].convex.cloud` and `.convex.site`, in the same region.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import process from "node:process";

type Env = Record<string, string | undefined>;

export type Target = {
	/** "local" runs on this machine; "cloud" is a Convex Cloud dev deployment. */
	kind: "local" | "cloud";
	/** The deployment's name, as the dashboard shows it. */
	name: string;
	/** Where clients call functions. */
	url: string;
	/** Where HTTP actions answer (sign in, MCP). */
	site: string;
	/** Added to the CLI's environment once every ambient selection variable is dropped. */
	cliEnv: Record<string, string>;
	/** Added to `convex env` and `convex logs`, so they reach this deployment and no other. */
	cliArgs: string[];
};

const backend = join(import.meta.dir, "..");
export const backendDir = backend;

/** Variables the Convex CLI selects a deployment by. */
const selection = [
	"CONVEX_DEPLOYMENT",
	"CONVEX_DEPLOY_KEY",
	"CONVEX_SELF_HOSTED_URL",
	"CONVEX_SELF_HOSTED_ADMIN_KEY",
	"CONVEX_AGENT_MODE",
	"CONVEX_URL",
	"CONVEX_SITE_URL",
];

const notDev = "These scripts only run on a local or dev deployment.";

function readEnvLocal(): Record<string, string> {
	let text = "";
	try {
		text = readFileSync(join(backend, ".env.local"), "utf8");
	} catch {
		return {};
	}
	const values: Record<string, string> = {};
	for (const line of text.split("\n")) {
		const match = line.match(/^\s*([A-Z_]+)\s*=\s*(.*?)\s*(#.*)?$/);
		if (match?.[1]) {
			values[match[1]] = match[2] ?? "";
		}
	}
	return values;
}

/**
 * The deployment to use. `env` is the caller's environment; `local` is backend/.env.local.
 * Bun loads .env.local into the environment too, so a value in both is treated as coming
 * from the file, not as an explicit choice.
 */
export function resolveTarget(
	env: Env = process.env,
	local: Record<string, string> = readEnvLocal(),
): Target {
	const selfHosted = Object.keys(local).find((name) =>
		name.startsWith("CONVEX_SELF_HOSTED_"),
	);
	if (selfHosted) {
		throw new Error(
			`backend/.env.local sets ${selfHosted}, which the CLI would follow. ${notDev}`,
		);
	}
	const target = env.CONVEX_DEPLOY_KEY
		? fromDeployKey(env.CONVEX_DEPLOY_KEY, env, local)
		: fromEnvLocal(local);
	checkUrls(target);
	return target;
}

// A deploy key starts with its kind and the deployment name: dev:name|secret.
const deployKey = /^([a-z]+):([a-z0-9-]+)\|/;

function fromDeployKey(
	key: string,
	env: Env,
	local: Record<string, string>,
): Target {
	const match = key.match(deployKey);
	if (match?.[1] !== "dev" || !match[2]) {
		throw new Error(
			`CONVEX_DEPLOY_KEY is ${match?.[1] ? `a ${match[1]}` : "not a deployment"} key. ${notDev}`,
		);
	}
	const name = match[2];
	// URLs: set explicitly, else .env.local's when it names this same deployment, else the
	// default region's. An .env.local for another deployment is never used.
	const sameAsFile = local.CONVEX_DEPLOYMENT?.split(":")[1] === name;
	const pick = (
		variable: "CONVEX_URL" | "CONVEX_SITE_URL",
		fallback: string,
	) => {
		const explicit = env[variable];
		if (explicit && explicit !== local[variable]) {
			return explicit;
		}
		return (sameAsFile && local[variable]) || fallback;
	};
	return {
		kind: "cloud",
		name,
		url: pick("CONVEX_URL", `https://${name}.convex.cloud`),
		site: pick("CONVEX_SITE_URL", `https://${name}.convex.site`),
		cliEnv: { CONVEX_DEPLOY_KEY: key },
		cliArgs: [],
	};
}

function fromEnvLocal(local: Record<string, string>): Target {
	const deployment = local.CONVEX_DEPLOYMENT ?? "";
	const url = local.CONVEX_URL;
	const site = local.CONVEX_SITE_URL;
	if (!(deployment && url && site)) {
		throw new Error(
			"No deployment configured. Run `bunx convex dev` in backend/ first (CONVEX_AGENT_MODE=anonymous for a local one), or set CONVEX_DEPLOY_KEY to a dev deploy key.",
		);
	}
	const [kind, name = ""] = deployment.split(":");
	if (kind === "anonymous" || kind === "local") {
		return {
			kind: "local",
			name,
			url,
			site,
			cliEnv: kind === "anonymous" ? { CONVEX_AGENT_MODE: "anonymous" } : {},
			cliArgs: [],
		};
	}
	if (kind === "dev" && /^[a-z0-9-]+$/.test(name)) {
		return {
			kind: "cloud",
			name,
			url,
			site,
			cliEnv: {},
			cliArgs: ["--deployment", name],
		};
	}
	throw new Error(
		`backend/.env.local points at a ${kind} deployment. ${notDev}`,
	);
}

const loopback = new Set(["127.0.0.1", "localhost", "[::1]"]);

function checkUrls(target: Target) {
	const url = new URL(target.url);
	const site = new URL(target.site);
	if (target.kind === "local") {
		for (const each of [url, site]) {
			if (each.protocol !== "http:" || !loopback.has(each.hostname)) {
				throw new Error(
					`A local deployment must answer on this machine, not ${each.origin}.`,
				);
			}
		}
		return;
	}
	const region = (host: string, suffix: string) =>
		host.match(
			new RegExp(`^${target.name}((?:\\.[a-z0-9-]+)?)\\.convex\\.${suffix}$`),
		)?.[1];
	const urlRegion =
		url.protocol === "https:" ? region(url.host, "cloud") : undefined;
	const siteRegion =
		site.protocol === "https:" ? region(site.host, "site") : undefined;
	if (
		urlRegion === undefined ||
		siteRegion === undefined ||
		urlRegion !== siteRegion
	) {
		throw new Error(
			`${url.origin} and ${site.origin} are not the URLs of ${target.name}.`,
		);
	}
}

/** The CLI's environment: the caller's, minus every selection variable, plus the target's. */
export function cliEnvironment(env: Env, target: Target): Env {
	const clean: Env = { ...env };
	for (const name of selection) {
		delete clean[name];
	}
	return { ...clean, ...target.cliEnv };
}

/**
 * How sign in codes reach a learner here. Codes in the log are for a local deployment only:
 * on the cloud they would sit in a log anyone with dashboard access reads.
 */
export function emailSender(
	kind: Target["kind"],
	names: Set<string>,
): { sender: "resend" | "log" | "none"; problem?: string } {
	const resend = names.has("RESEND_API_KEY") && names.has("AUTH_EMAIL_FROM");
	if (kind === "cloud" && names.has("AUTH_LOG_CODES")) {
		return {
			sender: resend ? "resend" : "none",
			problem:
				"AUTH_LOG_CODES is set on a cloud deployment; remove it: codes must not go to a cloud log",
		};
	}
	if (resend) {
		return { sender: "resend" };
	}
	if (kind === "local" && names.has("AUTH_LOG_CODES")) {
		return { sender: "log" };
	}
	return {
		sender: "none",
		problem:
			kind === "cloud"
				? "no email sender: set RESEND_API_KEY and AUTH_EMAIL_FROM"
				: "no email sender: run dev-setup (AUTH_LOG_CODES=1) or set Resend",
	};
}

/** Runs the Convex CLI on the target and returns its output; throws when it fails. */
export async function convex(
	target: Target,
	args: string[],
): Promise<{ stdout: string; stderr: string }> {
	const child = Bun.spawn(["bunx", "convex", ...args, ...target.cliArgs], {
		cwd: backend,
		env: cliEnvironment(process.env, target),
		stdout: "pipe",
		stderr: "pipe",
	});
	const [stdout, stderr, code] = await Promise.all([
		new Response(child.stdout).text(),
		new Response(child.stderr).text(),
		child.exited,
	]);
	if (code !== 0) {
		throw new Error(`convex ${args[0]} failed:\n${stderr || stdout}`);
	}
	return { stdout, stderr };
}

/** The names set on the deployment. Values never leave the CLI. */
export async function settingNames(target: Target): Promise<Set<string>> {
	const { stdout } = await convex(target, ["env", "list", "--names-only"]);
	return new Set(
		stdout
			.split("\n")
			.map((line) => line.trim())
			.filter((line) => /^[A-Z][A-Z0-9_]*$/.test(line)),
	);
}
