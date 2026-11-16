import { afterAll, describe, expect, test } from "bun:test";
import type { CodeSetup } from "@flawlezz/protocol";
import {
	existsSync,
	mkdirSync,
	mkdtempSync,
	readdirSync,
	rmSync,
	statSync,
	writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
	runnerFiles,
	startCodeSetup,
	type CodeService,
	type CodeSetupOptions,
	type RunnerFile,
} from "./code-setup.ts";
import { defined } from "./test-support.ts";

const folder = mkdtempSync(join(tmpdir(), "flawlezz-code-setup-"));
afterAll(() => rmSync(folder, { recursive: true, force: true }));

let made = 0;
const dataDir = () => join(folder, `data-${++made}`);

/** A stand in for flawlezz-sandbox: answers probe, lists one language when the store has refs, and runs anything. */
const sandboxScript = `#!/bin/sh
case "$1" in
  probe) printf '%s\\n' '{"available":true}' ;;
  images) if [ -d "$3/refs" ]; then printf '%s\\n' '[{"image":"python:3.13-slim","bytes":42}]'; else printf '%s\\n' '[]'; fi ;;
  run) cat > /dev/null; printf '%s\\n' '{"exit":0,"stdout":"hi\\n","stderr":"","truncated":false,"timedOut":false,"millis":5}' ;;
esac
`;

const contents: Record<string, Uint8Array> = {
	"flawlezz-sandbox": new TextEncoder().encode(sandboxScript),
	"flawlezz-sandbox-guest": new TextEncoder().encode("guest ".repeat(2000)),
	"libkrun.1.dylib": new TextEncoder().encode("krun ".repeat(3000)),
};
const sha256 = (bytes: Uint8Array) =>
	new Bun.CryptoHasher("sha256").update(bytes).digest("hex");
const entries = Object.entries(contents).map(([name, bytes]) => ({
	name,
	sha256: sha256(bytes),
	bytes: bytes.length,
	...(name.startsWith("flawlezz") ? { executable: true } : {}),
}));
const files = runnerFiles(entries, "https://downloads.test/runner/");
const total = Object.values(contents).reduce(
	(sum, bytes) => sum + bytes.length,
	0,
);

/** Serves the runner files in small chunks. A `held` file sends its first chunk and then waits until the download is stopped. */
function fakeFetch({
	served = contents,
	held,
}: {
	served?: Record<string, Uint8Array>;
	held?: string;
} = {}) {
	const asked: string[] = [];
	const fetcher = ((input: string | URL | Request, init?: RequestInit) => {
		const url = String(input);
		asked.push(url);
		const name = url.slice(url.lastIndexOf("/") + 1);
		const bytes = served[name];
		if (!bytes) {
			return Promise.resolve(new Response("missing", { status: 404 }));
		}
		const chunks = Array.from(
			{ length: Math.ceil(bytes.length / 1000) },
			(_, i) => bytes.slice(i * 1000, (i + 1) * 1000),
		);
		let sent = 0;
		const body = new ReadableStream<Uint8Array>({
			async pull(controller) {
				if (name === held && sent > 0) {
					const signal = init?.signal;
					if (signal?.aborted) {
						throw signal.reason;
					}
					await new Promise((_, reject) =>
						signal?.addEventListener("abort", () => reject(signal.reason)),
					);
					return;
				}
				const chunk = chunks.shift();
				if (!chunk) {
					return controller.close();
				}
				sent += 1;
				controller.enqueue(chunk);
			},
		});
		return Promise.resolve(
			new Response(body, {
				headers: { "content-length": String(bytes.length) },
			}),
		);
	}) as typeof fetch;
	return { fetcher, asked };
}

function start(options: Partial<CodeSetupOptions> & { dataDir: string }) {
	return startCodeSetup({
		files,
		fetch: fakeFetch().fetcher,
		platform: () => undefined,
		progressMillis: 0,
		...options,
	});
}

/** Records every setup the service publishes and resolves once one matches. */
function watch(service: CodeService) {
	const seen: CodeSetup[] = [];
	const waiting: {
		matches: (setup: CodeSetup) => boolean;
		resolve: (setup: CodeSetup) => void;
	}[] = [];
	service.subscribe((setup) => {
		seen.push(setup);
		for (const wait of waiting.splice(0)) {
			if (wait.matches(setup)) {
				wait.resolve(setup);
			} else {
				waiting.push(wait);
			}
		}
	});
	return {
		seen,
		until: (matches: (setup: CodeSetup) => boolean) =>
			new Promise<CodeSetup>((resolve) =>
				seen.some(matches)
					? resolve(defined(seen.find(matches)))
					: waiting.push({ matches, resolve }),
			),
	};
}

const request = {
	image: "alpine:3.20",
	files: { "m.sh": "echo hi" },
	command: ["sh", "m.sh"],
};

describe("code setup", () => {
	test("turning on downloads each file with progress, checks it, installs it, and makes the runner ready", async () => {
		const dir = dataDir();
		const service = await start({ dataDir: dir });
		expect(service.setup).toEqual({ status: "off", downloadBytes: total });
		expect(service.runner.availability).toMatchObject({ available: false });
		const { seen, until } = watch(service);

		expect(await service.execute({ type: "turn-on-code" })).toEqual({
			ok: true,
		});
		expect(await until((s) => s.status === "ready")).toEqual({
			status: "ready",
			languages: [],
		});

		const progress = seen.flatMap((s) =>
			s.status === "downloading" ? [s] : [],
		);
		expect(progress.length).toBeGreaterThan(2);
		expect(progress.every((s) => s.total === total)).toBe(true);
		expect(progress.map((s) => s.done)).toEqual(
			[...progress.map((s) => s.done)].sort((a, b) => a - b),
		);
		expect(progress.at(-1)?.done).toBe(total);
		expect(
			statSync(join(dir, "runner", "flawlezz-sandbox")).mode & 0o111,
		).not.toBe(0);
		expect(statSync(join(dir, "runner", "libkrun.1.dylib")).mode & 0o111).toBe(
			0,
		);
		expect(service.runner.availability).toEqual({ available: true });
		expect(await service.runner.run(request)).toMatchObject({
			ok: true,
			outcome: { stdout: "hi\n" },
		});
	});

	test("an installed runner is ready at start without downloading again", async () => {
		const dir = dataDir();
		const first = await start({ dataDir: dir });
		const { until } = watch(first);
		await first.execute({ type: "turn-on-code" });
		await until((s) => s.status === "ready");

		const { fetcher, asked } = fakeFetch();
		const again = await start({ dataDir: dir, fetch: fetcher });
		expect(again.setup).toEqual({ status: "ready", languages: [] });
		expect(again.runner.availability).toEqual({ available: true });
		expect(asked).toEqual([]);
	});

	test("a runner installed from other files is offered again rather than used", async () => {
		const dir = dataDir();
		const first = await start({ dataDir: dir });
		const { until } = watch(first);
		await first.execute({ type: "turn-on-code" });
		await until((s) => s.status === "ready");

		const newer = files.map((file) =>
			file.name === "libkrun.1.dylib"
				? { ...file, sha256: "0".repeat(64) }
				: file,
		);
		expect((await start({ dataDir: dir, files: newer })).setup).toMatchObject({
			status: "off",
		});
	});

	test("a file that does not match its checksum installs nothing and says why", async () => {
		const dir = dataDir();
		const tampered = {
			...contents,
			"flawlezz-sandbox-guest": new TextEncoder().encode("evil ".repeat(2400)),
		};
		const service = await start({
			dataDir: dir,
			fetch: fakeFetch({ served: tampered }).fetcher,
		});
		const { until } = watch(service);

		await service.execute({ type: "turn-on-code" });
		const off = await until(
			(s) => s.status === "off" && s.problem !== undefined,
		);
		expect(off).toEqual({
			status: "off",
			downloadBytes: total,
			problem: expect.stringContaining("flawlezz-sandbox-guest"),
		});
		expect(readdirSync(dir)).toEqual([]);
		expect(service.runner.availability).toMatchObject({ available: false });
	});

	test("a download the server refuses installs nothing and says why", async () => {
		const dir = dataDir();
		const { "libkrun.1.dylib": _, ...partial } = contents;
		const service = await start({
			dataDir: dir,
			fetch: fakeFetch({ served: partial }).fetcher,
		});
		const { until } = watch(service);

		await service.execute({ type: "turn-on-code" });
		expect(
			await until((s) => s.status === "off" && s.problem !== undefined),
		).toMatchObject({ problem: expect.stringContaining("404") });
		expect(readdirSync(dir)).toEqual([]);
	});

	test("turning off during the download stops it and leaves nothing", async () => {
		const dir = dataDir();
		const service = await start({
			dataDir: dir,
			fetch: fakeFetch({ held: "flawlezz-sandbox-guest" }).fetcher,
		});
		const { until } = watch(service);

		await service.execute({ type: "turn-on-code" });
		await until((s) => s.status === "downloading" && s.done > 0);
		expect(await service.execute({ type: "turn-off-code" })).toEqual({
			ok: true,
		});
		expect(service.setup).toEqual({ status: "off", downloadBytes: total });
		expect(readdirSync(dir)).toEqual([]);
	});

	test("turning off removes the runner and keeps the languages", async () => {
		const dir = dataDir();
		const service = await start({ dataDir: dir });
		const { until } = watch(service);
		await service.execute({ type: "turn-on-code" });
		await until((s) => s.status === "ready");
		mkdirSync(join(dir, "sandbox", "refs"), { recursive: true });

		expect(await service.execute({ type: "turn-off-code" })).toEqual({
			ok: true,
		});
		expect(service.setup).toEqual({ status: "off", downloadBytes: total });
		expect(existsSync(join(dir, "runner"))).toBe(false);
		expect(existsSync(join(dir, "sandbox", "refs"))).toBe(true);
		expect(await service.runner.run(request)).toMatchObject({ ok: false });
	});

	test("a computer that cannot run VMs is unavailable and never downloads", async () => {
		const { fetcher, asked } = fakeFetch();
		const service = await start({
			dataDir: dataDir(),
			fetch: fetcher,
			platform: () => "running code needs a Mac with Apple silicon",
		});
		expect(service.setup).toEqual({
			status: "unavailable",
			reason: "running code needs a Mac with Apple silicon",
		});
		expect(await service.execute({ type: "turn-on-code" })).toMatchObject({
			ok: false,
		});
		expect(asked).toEqual([]);
		expect(service.runner.availability).toEqual({
			available: false,
			reason: "running code needs a Mac with Apple silicon",
		});
	});

	test("a sandbox built on this computer is used as is, with nothing to download", async () => {
		const dir = dataDir();
		const binary = join(folder, `built-${made}`);
		writeFileSync(binary, sandboxScript, { mode: 0o755 });
		const { fetcher, asked } = fakeFetch();
		const service = await start({
			dataDir: dir,
			fetch: fetcher,
			builtHere: binary,
		});
		expect(service.setup).toEqual({
			status: "ready",
			languages: [],
			builtHere: true,
		});
		expect(service.runner.availability).toEqual({ available: true });
		expect(asked).toEqual([]);
	});

	test("a sandbox built here turns off and on again, stays off across a restart, and keeps its program", async () => {
		const dir = dataDir();
		const binary = join(folder, `built-off-${made}`);
		writeFileSync(binary, sandboxScript, { mode: 0o755 });
		const { fetcher, asked } = fakeFetch();
		const service = await start({
			dataDir: dir,
			fetch: fetcher,
			builtHere: binary,
		});

		expect(await service.execute({ type: "turn-off-code" })).toEqual({
			ok: true,
		});
		expect(service.setup).toEqual({ status: "off", downloadBytes: 0 });
		expect(service.runner.availability).toMatchObject({ available: false });
		expect(statSync(binary).isFile()).toBe(true);

		const restarted = await start({
			dataDir: dir,
			fetch: fetcher,
			builtHere: binary,
		});
		expect(restarted.setup).toEqual({ status: "off", downloadBytes: 0 });

		expect(await restarted.execute({ type: "turn-on-code" })).toEqual({
			ok: true,
		});
		expect(restarted.setup).toEqual({
			status: "ready",
			languages: [],
			builtHere: true,
		});
		expect(restarted.runner.availability).toEqual({ available: true });
		expect(
			(await start({ dataDir: dir, fetch: fetcher, builtHere: binary })).setup
				.status,
		).toBe("ready");
		expect(asked).toEqual([]);
	});

	test("the download is refused in words while no release is published", async () => {
		const dir = dataDir();
		const service = await start({
			dataDir: dir,
			files: runnerFiles(entries, ""),
		});
		expect(await service.execute({ type: "turn-on-code" })).toMatchObject({
			ok: false,
		});
		expect(service.setup).toEqual({
			status: "off",
			downloadBytes: total,
			problem: "the download is not published yet",
		});
	});

	test("clearing the languages empties the store and keeps the runner", async () => {
		const dir = dataDir();
		mkdirSync(join(dir, "sandbox", "refs"), { recursive: true });
		mkdirSync(join(dir, "sandbox", "images", "sha256-abc"), {
			recursive: true,
		});
		const service = await start({ dataDir: dir });
		const { until } = watch(service);
		await service.execute({ type: "turn-on-code" });
		expect(await until((s) => s.status === "ready")).toEqual({
			status: "ready",
			languages: [{ image: "python:3.13-slim", bytes: 42 }],
		});

		expect(await service.execute({ type: "clear-code-languages" })).toEqual({
			ok: true,
		});
		expect(service.setup).toEqual({ status: "ready", languages: [] });
		expect(existsSync(join(dir, "sandbox", "refs"))).toBe(false);
		expect(existsSync(join(dir, "sandbox", "images"))).toBe(false);
		expect(existsSync(join(dir, "runner", "flawlezz-sandbox"))).toBe(true);
	});
});

test("runner files take their address from the release base", () => {
	const [first] = runnerFiles(
		[{ name: "flawlezz-sandbox", sha256: "ab", bytes: 3, executable: true }],
		"https://example.test/v1/",
	);
	expect(first).toEqual({
		name: "flawlezz-sandbox",
		url: "https://example.test/v1/flawlezz-sandbox",
		sha256: "ab",
		bytes: 3,
		executable: true,
	} satisfies RunnerFile);
});
