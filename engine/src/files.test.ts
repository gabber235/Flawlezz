import { afterEach, beforeEach, describe, expect, spyOn, test } from "bun:test";
import {
	mkdir,
	mkdtemp,
	readdir,
	readFile,
	rm,
	writeFile,
} from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { readJson, writeFileAtomic } from "./files.ts";

let dir: string;
let problems: ReturnType<typeof spyOn<Console, "error">>;

beforeEach(async () => {
	dir = await mkdtemp(join(tmpdir(), "flawlezz-files-"));
	problems = spyOn(console, "error").mockImplementation(() => undefined);
});

afterEach(async () => {
	problems.mockRestore();
	await rm(dir, { recursive: true, force: true });
});

describe("writeFileAtomic", () => {
	test("creates missing folders and writes the text", async () => {
		const path = join(dir, "a", "b", "c", "file.json");
		await writeFileAtomic(path, '{"word":"naïve 日本 🙂"}');
		expect(await readFile(path, "utf8")).toBe('{"word":"naïve 日本 🙂"}');
	});

	test("writes bytes as they are", async () => {
		const path = join(dir, "bytes.bin");
		const bytes = new Uint8Array([0, 255, 10, 13, 0xef, 0xbb, 0xbf]);
		await writeFileAtomic(path, bytes);
		expect(new Uint8Array(await readFile(path))).toEqual(bytes);
	});

	test("replaces an existing file and leaves no temporary files", async () => {
		const path = join(dir, "file.txt");
		await writeFileAtomic(path, "a much longer first version");
		await writeFileAtomic(path, "short");
		expect(await readFile(path, "utf8")).toBe("short");
		expect(await readdir(dir)).toEqual(["file.txt"]);
	});

	test("writes an empty file", async () => {
		const path = join(dir, "empty");
		await writeFileAtomic(path, "");
		expect(await readFile(path, "utf8")).toBe("");
	});

	test("concurrent writes to one path leave one whole version and no temporary files", async () => {
		const path = join(dir, "nested", "race.json");
		const versions = Array.from({ length: 30 }, (_, i) =>
			JSON.stringify({ i, text: "x".repeat(1000 * (i + 1)) }),
		);
		await Promise.all(versions.map((v) => writeFileAtomic(path, v)));
		expect(versions).toContain(await readFile(path, "utf8"));
		expect(await readdir(join(dir, "nested"))).toEqual(["race.json"]);
	});

	test("a write that cannot land rejects and leaves no temporary file behind", async () => {
		// A non empty folder at the path makes the rename fail after the temporary file is written.
		const path = join(dir, "taken");
		await mkdir(join(path, "inside"), { recursive: true });
		await expect(writeFileAtomic(path, "data")).rejects.toThrow();
		expect(await readdir(dir)).toEqual(["taken"]);
	});

	test("a file where the folder should be rejects", async () => {
		await writeFile(join(dir, "blocker"), "not a folder");
		await expect(
			writeFileAtomic(join(dir, "blocker", "file.json"), "{}"),
		).rejects.toThrow();
	});
});

describe("readJson", () => {
	test("reads what writeFileAtomic wrote", async () => {
		const path = join(dir, "round.json");
		const value = { text: "Ελληνικά\u0000 \u{1f600}", list: [1, null, true] };
		await writeFileAtomic(path, JSON.stringify(value));
		expect(await readJson(path)).toEqual(value);
		expect(problems).not.toHaveBeenCalled();
	});

	test("a missing file or folder is undefined without a log", async () => {
		expect(await readJson(join(dir, "missing.json"))).toBe(undefined);
		expect(await readJson(join(dir, "no", "such", "file.json"))).toBe(
			undefined,
		);
		expect(problems).not.toHaveBeenCalled();
	});

	test("an empty, half written or garbled file is undefined and logged", async () => {
		const cases = ["", '{"conversation": {"id": "main", "mess', "\u0000\u0000"];
		for (const [i, text] of cases.entries()) {
			const path = join(dir, `bad-${i}.json`);
			// biome-ignore lint/performance/noAwaitInLoops: one case after another keeps failures readable.
			await writeFile(path, text);
			expect(await readJson(path)).toBe(undefined);
		}
		expect(problems).toHaveBeenCalledTimes(cases.length);
		expect(String(problems.mock.calls[0]?.[0])).toContain("bad-0.json");
	});

	test("a folder at the path is undefined", async () => {
		const path = join(dir, "folder.json");
		await mkdir(path);
		expect(await readJson(path)).toBe(undefined);
	});

	test("a temporary file left by a crash does not change what is read", async () => {
		const path = join(dir, "state.json");
		await writeFileAtomic(path, '{"version":1}');
		await writeFile(`${path}.123.abc.tmp`, '{"vers');
		expect(await readJson(path)).toEqual({ version: 1 });
	});
});
