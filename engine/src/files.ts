import { mkdir, rename, rm, writeFile } from "node:fs/promises";
import { dirname } from "node:path";
import process from "node:process";
import { logProblem } from "./log.ts";

/** Writes through a temporary file and a rename, so a crash never leaves half a file. Creates the folder. */
export async function writeFileAtomic(
	path: string,
	data: string | Uint8Array,
): Promise<void> {
	await mkdir(dirname(path), { recursive: true });
	const temporary = `${path}.${process.pid}.${crypto.randomUUID()}.tmp`;
	try {
		await writeFile(temporary, data);
		await rename(temporary, path);
	} catch (error) {
		// A failed write or rename would otherwise leave the temporary file behind for good.
		await rm(temporary, { force: true });
		throw error;
	}
}

/** Reads a JSON file; a missing file is `undefined`, an unreadable one is logged and `undefined`. */
export async function readJson(path: string): Promise<unknown> {
	const file = Bun.file(path);
	if (!(await file.exists())) {
		return undefined;
	}
	try {
		return await file.json();
	} catch (error) {
		logProblem(`${path} is unreadable; starting fresh:`, error);
		return undefined;
	}
}
