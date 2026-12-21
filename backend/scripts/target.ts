// Which deployment the dev scripts talk to, and the guard that keeps them off production.
//
// A target comes from CONVEX_DEPLOY_KEY when it is set, otherwise from backend/.env.local,
// which `bunx convex dev` writes. Only a local deployment or a cloud *dev* deployment is
// accepted: a production or preview deploy key, or a .env.local naming one, stops the script
// before it runs any Convex command.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import process from "node:process";

export type Target = {
	/** "local" runs on this machine; "cloud" is a Convex Cloud dev deployment. */
	kind: "local" | "cloud";
	/** The deployment's name, as the dashboard shows it. */
	name: string;
	/** Where clients call functions. */
	url: string;
	/** Where HTTP actions answer (sign in, MCP). */
	site: string;
	/** Environment for the `convex` CLI, so it reaches this deployment and no other. */
	cliEnv: Record<string, string>;
};

const backend = join(import.meta.dir, "..");

function readEnvLocal(): Record<string, string> {
	const path = join(backend, ".env.local");
	const values: Record<string, string> = {};
	let text = "";
	try {
		text = readFileSync(path, "utf8");
	} catch {
		return values;
	}
	for (const line of text.split("\n")) {
		const match = line.match(/^\s*([A-Z_]+)\s*=\s*(.*?)\s*(#.*)?$/);
		if (match?.[1]) values[match[1]] = match[2] ?? "";
	}
	return values;
}

export function resolveTarget(
	env: Record<string, string | undefined> = process.env,
	local: Record<string, string> = readEnvLocal(),
): Target {
	const key = env.CONVEX_DEPLOY_KEY;
	return key ? fromDeployKey(key, env) : fromEnvLocal(local);
}

// A deploy key starts with its kind and the deployment name: dev:name|secret.
const deployKey = /^([a-z]+):([a-z0-9-]+)\|/;

function fromDeployKey(
	key: string,
	env: Record<string, string | undefined>,
): Target {
	const match = key.match(deployKey);
	if (match?.[1] !== "dev" || !match[2]) {
		throw new Error(
			`CONVEX_DEPLOY_KEY is ${match?.[1] ? `a ${match[1]}` : "not a deployment"} key. These scripts only run on a dev deployment.`,
		);
	}
	const name = match[2];
	return {
		kind: "cloud",
		name,
		url: env.CONVEX_URL ?? `https://${name}.convex.cloud`,
		site: env.CONVEX_SITE_URL ?? `https://${name}.convex.site`,
		cliEnv: { CONVEX_DEPLOY_KEY: key },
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
		};
	}
	if (kind === "dev") {
		return { kind: "cloud", name, url, site, cliEnv: {} };
	}
	throw new Error(
		`backend/.env.local points at a ${kind} deployment. These scripts only run on a dev deployment.`,
	);
}

/** Runs the Convex CLI on the target and returns its output; throws when it fails. */
export async function convex(
	target: Target,
	args: string[],
): Promise<{ stdout: string; stderr: string }> {
	const process_ = Bun.spawn(["bunx", "convex", ...args], {
		cwd: backend,
		env: withoutDeployKey({ ...process.env, ...target.cliEnv }, target),
		stdout: "pipe",
		stderr: "pipe",
	});
	const [stdout, stderr, code] = await Promise.all([
		new Response(process_.stdout).text(),
		new Response(process_.stderr).text(),
		process_.exited,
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

// A dev deploy key in the environment would override .env.local; keep it only when the
// target came from it.
function withoutDeployKey(
	env: Record<string, string | undefined>,
	target: Target,
): Record<string, string | undefined> {
	if (!target.cliEnv.CONVEX_DEPLOY_KEY) {
		const { CONVEX_DEPLOY_KEY: _, ...rest } = env;
		return rest;
	}
	return env;
}

export const backendDir = backend;
