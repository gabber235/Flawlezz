import { describe, expect, test } from "bun:test";
import {
	messageId,
	type CodeRunPart,
	type Message,
	type PadVisual,
	type WorkspaceVisual,
} from "@flawlezz/protocol";
import {
	lastSent,
	newestShowing,
	outcome,
	padLines,
	runsOf,
	sendsOf,
	sentBefore,
} from "./workspace.ts";

const visual: WorkspaceVisual = {
	kind: "visual",
	name: "mean",
	title: "Mean",
	workspace: {
		language: "Python",
		image: "python:3.13-slim",
		files: { "main.py": "start" },
		run: ["python3", "main.py"],
	},
};
const ok = {
	ok: true as const,
	exit: 0,
	stdout: "",
	stderr: "",
	truncated: false,
	timedOut: false,
	millis: 240,
};
const run = (
	files: Record<string, string>,
	result: CodeRunPart["result"] = ok,
	mode: CodeRunPart["mode"] = "run",
	workspace = "mean",
): CodeRunPart => ({ kind: "code-run", workspace, mode, files, result });
const message = (id: string, part: Message["parts"][number]): Message => ({
	id: messageId(id),
	role:
		part.kind === "code-run" || part.kind === "pad-sent" ? "learner" : "tutor",
	status: "complete",
	parts: [part],
});

describe("workspace", () => {
	test("runs count from the workspace's own showing, and the files pick up where the last run left off", () => {
		const messages = [
			message("a", run({ "main.py": "older showing" })),
			message("v", visual),
			message("b", run({ "main.py": "mine" }, ok, "run", "other")),
			message("c", run({ "main.py": "mine" })),
		];
		expect(runsOf(messages, messageId("v")).map((r) => r.id)).toEqual([
			messageId("c"),
		]);
		expect(runsOf([message("v", visual)], messageId("v"))).toEqual([]);
	});

	test("each outcome has words the learner reads at a glance", () => {
		expect(outcome(run({}, ok))).toEqual({
			tone: "ok",
			headline: "Ran in 0.2 s",
			chip: "Ran it",
		});
		expect(outcome(run({}, { ...ok, exit: 1 }))).toEqual({
			tone: "fail",
			headline: "Stopped with exit code 1",
			chip: "Ran it: exit 1",
		});
		expect(outcome(run({}, { ...ok, exit: null, timedOut: true }))).toEqual({
			tone: "fail",
			headline: "Stopped: it ran past the time limit",
			chip: "Ran it: too long",
		});
		expect(outcome(run({}, ok, "check"))).toEqual({
			tone: "pass",
			headline: "Check passed",
			chip: "Check passed",
		});
		expect(outcome(run({}, { ...ok, exit: 1 }, "check"))).toEqual({
			tone: "fail",
			headline: "Not yet: the check failed",
			chip: "Check: not yet",
		});
		expect(outcome(run({}, { ok: false, error: "no such image" }))).toEqual({
			tone: "error",
			headline: "Couldn't run it: no such image",
			chip: "Couldn't run",
		});
	});

	test("a pad opens on the draft, else what was last sent from this showing, else the tutor's lines, never on nothing", () => {
		const pad: PadVisual = {
			kind: "visual",
			name: "roots",
			title: "Solve",
			pad: { lines: ["x^2=4"] },
		};
		const messages = [
			message("p", pad),
			message("s1", {
				kind: "pad-sent",
				pad: "roots",
				lines: ["x^2=4", "x=2"],
			}),
			message("s2", { kind: "pad-sent", pad: "other", lines: ["y"] }),
		];
		const sends = sendsOf(messages, messageId("p"));
		expect(sends.map((s) => s.id)).toEqual([messageId("s1")]);
		expect(padLines(pad.pad, sends, ["mine"])).toEqual(["mine"]);
		expect(padLines(pad.pad, sends, undefined)).toEqual(["x^2=4", "x=2"]);
		expect(padLines(pad.pad, [], undefined)).toEqual(["x^2=4"]);
		expect(padLines({ lines: [] }, [], undefined)).toEqual([""]);
	});

	test("every send is the whole pad, so lines the learner deleted before a later send stay deleted", () => {
		const pad: PadVisual = {
			kind: "visual",
			name: "roots",
			title: "Solve",
			pad: { lines: [] },
		};
		const strokes = [{ pen: "ink" as const, points: [1, 2, 0.5] }];
		const messages = [
			message("p", pad),
			message("s1", { kind: "pad-sent", pad: "roots", lines: ["x=2"] }),
			message("s2", {
				kind: "pad-sent",
				pad: "roots",
				lines: [],
				drawing: { strokes },
			}),
		];
		const sends = sendsOf(messages, messageId("p"));
		expect(lastSent(sends)).toEqual({
			kind: "pad-sent",
			pad: "roots",
			lines: [],
			drawing: { strokes },
		});
		expect(padLines(pad.pad, sends, undefined)).toEqual([""]);
		expect(lastSent([])).toBeUndefined();
	});

	test("only the newest showing of a visual takes commands; an older one is for looking back", () => {
		const pad: PadVisual = {
			kind: "visual",
			name: "roots",
			title: "Solve",
			pad: { lines: [] },
		};
		const messages = [
			message("p", pad),
			message("s1", { kind: "pad-sent", pad: "roots", lines: ["x=2"] }),
			message("p2", pad),
		];
		expect(newestShowing(messages, messageId("p"))).toBe(false);
		expect(newestShowing(messages, messageId("p2"))).toBe(true);
		expect(newestShowing(messages, messageId("s1"))).toBe(false);
	});

	test("a sent card compares with the send before it from the same showing of the pad", () => {
		const pad: PadVisual = {
			kind: "visual",
			name: "roots",
			title: "Solve",
			pad: { lines: [] },
		};
		const first = { kind: "pad-sent" as const, pad: "roots", lines: ["x=2"] };
		const messages = [
			message("p", pad),
			message("s1", first),
			message("t", { kind: "text", text: "and?" }),
			message("s2", { kind: "pad-sent", pad: "roots", lines: ["x=2", "x=3"] }),
			message("p2", pad),
			message("s3", { kind: "pad-sent", pad: "roots", lines: ["y"] }),
		];
		expect(sentBefore(messages, 1)).toBeUndefined();
		expect(sentBefore(messages, 3)).toEqual(first);
		expect(sentBefore(messages, 5)).toBeUndefined();
	});
});
