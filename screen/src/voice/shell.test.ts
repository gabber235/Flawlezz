import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { fakeTauri, flush } from "../testing/tauri.ts";
import { type VoiceEvent, type VoiceShell, voiceProblem } from "./shell.ts";

describe("voiceProblem", () => {
	test("says what went wrong, from an error or the plain text a shell command rejects with", () => {
		expect(voiceProblem(new Error("No microphone."))).toBe("No microphone.");
		expect(voiceProblem("Microphone access was denied.")).toBe(
			"Microphone access was denied.",
		);
	});

	test("an empty reason still says something", () => {
		expect(voiceProblem("")).toBe("Voice stopped working.");
		// biome-ignore lint/suspicious/useErrorMessage: an error without a message is the case under test
		expect(voiceProblem(new Error(""))).toBe("Voice stopped working.");
	});
});

describe("the Mac app's voice", () => {
	const events = [
		"voice-heard",
		"voice-level",
		"voice-download",
		"voice-stopped",
	];
	let tauri: ReturnType<typeof fakeTauri>;
	let shell: VoiceShell;

	beforeEach(async () => {
		tauri = fakeTauri((command) =>
			command === "voice_recognizers" ? [{ id: "apple" }] : null,
		);
		// A fresh copy of the module, so it picks the shell now that it runs "in the app".
		const fresh = "./shell.ts?in-app";
		const loaded = (await import(fresh)) as typeof import("./shell.ts");
		if (!loaded.voiceShell) {
			throw new Error("the Mac app has no voice");
		}
		shell = loaded.voiceShell;
	});

	afterEach(() => tauri.restore());

	test("asks the shell for each thing by its command", async () => {
		expect(await shell.recognizers()).toEqual([{ id: "apple" }] as never);
		await shell.choose("whisper");
		await shell.download("whisper");
		await shell.start();
		await shell.stop();
		expect(tauri.commands).toEqual([
			{ command: "voice_recognizers", args: {} },
			{ command: "voice_choose", args: { id: "whisper" } },
			{ command: "voice_download", args: { id: "whisper" } },
			{ command: "voice_start", args: {} },
			{ command: "voice_stop", args: {} },
		]);
	});

	test("turns the shell's events into voice events", async () => {
		const seen: VoiceEvent[] = [];
		const stop = shell.listen((event) => seen.push(event));
		await flush();
		tauri.emit("voice-heard", { text: "two" });
		tauri.emit("voice-level", { level: 0.4 });
		tauri.emit("voice-download", { id: "w", doneMb: 1, totalMb: 9 });
		tauri.emit("voice-stopped", { problem: "No microphone." });
		expect(seen).toEqual([
			{ type: "heard", text: "two" },
			{ type: "level", level: 0.4 },
			{ type: "download", id: "w", doneMb: 1, totalMb: 9 },
			{ type: "stopped", problem: "No microphone." },
		]);
		stop();
		await flush();
		expect(events.map(tauri.listeners)).toEqual([0, 0, 0, 0]);
	});

	test("stopping before the shell confirmed the listeners still removes them all", async () => {
		tauri.holdListens();
		const seen: VoiceEvent[] = [];
		const stop = shell.listen((event) => seen.push(event));
		stop();
		tauri.releaseListens();
		await flush();
		expect(events.map(tauri.listeners)).toEqual([0, 0, 0, 0]);
		tauri.emit("voice-heard", { text: "late" });
		expect(seen).toEqual([]);
	});
});
