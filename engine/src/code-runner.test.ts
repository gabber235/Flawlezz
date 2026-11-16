import { afterAll, describe, expect, test } from "bun:test";
import {
	chmodSync,
	mkdtempSync,
	readFileSync,
	rmSync,
	writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { startCodeRunner } from "./code-runner.ts";

const folder = mkdtempSync(join(tmpdir(), "flawlezz-runner-"));
afterAll(() => rmSync(folder, { recursive: true, force: true }));

/** A stand in for flawlezz-sandbox: a shell script that answers each command with fixed JSON and keeps what it was given. */
function fakeSandbox(
	name: string,
	answers: { probe: string; run?: string; exit?: number },
) {
	const path = join(folder, name);
	const seen = join(folder, `${name}.seen`);
	writeFileSync(
		path,
		`#!/bin/sh
case "$1" in
  probe) printf '%s\n' '${answers.probe}' ;;
  run) echo "$@" > '${seen}.args'; cat > '${seen}'; printf '%s\n' '${answers.run ?? "{}"}'; exit ${answers.exit ?? 0} ;;
esac
`,
	);
	chmodSync(path, 0o755);
	return {
		path,
		request: () => JSON.parse(readFileSync(seen, "utf8")),
		args: () => readFileSync(`${seen}.args`, "utf8").trim(),
	};
}

const outcome = {
	exit: 0,
	stdout: "45\n",
	stderr: "",
	truncated: false,
	timedOut: false,
	millis: 83,
};
const request = {
	image: "python:3.13-slim",
	// biome-ignore lint/security/noSecrets: Python source, not a secret.
	files: { "main.py": "print(sum(range(10)))" },
	command: ["python3", "main.py"],
};

describe("code runner", () => {
	test("a run goes to the sandbox on stdin with the store, and its outcome comes back", async () => {
		const sandbox = fakeSandbox("works", {
			probe: '{"available":true,"backend":"libkrun"}',
			run: JSON.stringify(outcome),
		});
		const runner = await startCodeRunner({
			binary: sandbox.path,
			store: join(folder, "store"),
		});
		expect(runner.availability).toEqual({ available: true });
		expect(await runner.run(request)).toEqual({ ok: true, outcome });
		expect(sandbox.request()).toEqual(request);
		expect(sandbox.args()).toBe(`run --store ${join(folder, "store")}`);
	});

	test("a computer that cannot run VMs says why, and runs are refused without starting the sandbox", async () => {
		const sandbox = fakeSandbox("no-vms", {
			probe: '{"available":false,"reason":"running code needs KVM"}',
		});
		const runner = await startCodeRunner({
			binary: sandbox.path,
			store: join(folder, "store"),
		});
		expect(runner.availability).toEqual({
			available: false,
			reason: "running code needs KVM",
		});
		expect(await runner.run(request)).toEqual({
			ok: false,
			error: "running code needs KVM",
		});
	});

	test("without the sandbox program the runner is unavailable", async () => {
		const missing = await startCodeRunner({
			binary: join(folder, "nowhere"),
			store: join(folder, "store"),
		});
		expect(missing.availability).toMatchObject({ available: false });
		const unset = await startCodeRunner({
			binary: undefined,
			store: join(folder, "store"),
		});
		expect(unset.availability).toEqual({
			available: false,
			reason: "this build has no code runner",
		});
	});

	test("a run that fails in the sandbox comes back as its reason", async () => {
		const sandbox = fakeSandbox("fails", {
			probe: '{"available":true}',
			run: '{"error":"python:9 is not an image"}',
			exit: 1,
		});
		const runner = await startCodeRunner({
			binary: sandbox.path,
			store: join(folder, "store"),
		});
		expect(await runner.run(request)).toEqual({
			ok: false,
			error: "python:9 is not an image",
		});
	});
});
