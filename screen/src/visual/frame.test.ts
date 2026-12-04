import { afterEach, describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { useLayoutEffect } from "react";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import {
	answerFrame,
	frameHost,
	useAnswerFrame,
	type VisualTheme,
	visualDocument,
} from "./frame.ts";

const theme: VisualTheme = {
	bg: "#000",
	panel: "#111",
	ink: "#fff",
	soft: "#888",
	line: "#333",
	primary: "#55f",
	mint: "#2b9",
	coral: "#f75",
	sun: "#fc3",
	grey: "#ccc",
};

describe("visualDocument", () => {
	test("a scene cannot close its script element early", () => {
		const doc = visualDocument({
			// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
			code: 'const s = "</script><script>alert(1)</script>";',
			kit: "",
			theme,
		});
		// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
		expect(doc).not.toContain("</script><script>alert(1)");
		// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
		expect(doc).toContain('"<\\/script><script>alert(1)<\\/script>"');
	});
});

describe("the frame's host page", () => {
	const host = readFileSync(
		new URL("../../public/visual-frame.html", import.meta.url),
		"utf8",
	);

	test("allows no network, only inline scripts and styles", () => {
		expect(host).toContain(
			`content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; font-src data:; img-src data:"`,
		);
	});
});

describe("frameHost", () => {
	test("in the app, the shell's visual scheme at the address Tauri gives", () => {
		const asked: string[] = [];
		const convert = (path: string, protocol: string) => {
			asked.push(`${protocol}:${path}`);
			return "visual://localhost/";
		};
		expect(frameHost(convert)).toBe("visual://localhost/");
		expect(asked).toEqual(["visual:"]);
	});

	test("in a browser, the page beside the screen", () => {
		expect(frameHost()).toBe("/visual-frame.html");
	});
});

describe("answerFrame", () => {
	const setup = () => {
		const host = new EventTarget();
		const frame = {
			sent: [] as unknown[],
			postMessage(message: unknown) {
				frame.sent.push(message);
			},
		};
		const problems: string[] = [];
		const stop = answerFrame(
			host,
			{ current: { contentWindow: frame } },
			{
				current: {
					document: "<p>scene</p>",
					onProblem: (problem) => problems.push(problem),
				},
			},
		);
		const send = (data: unknown, source: unknown = frame) =>
			host.dispatchEvent(Object.assign(new Event("message"), { data, source }));
		return { frame, problems, stop, send };
	};

	test("hands a ready host page the scene's document", () => {
		const { frame, send } = setup();
		send({ kit: "ready" });
		expect(frame.sent).toEqual([{ visual: "<p>scene</p>" }]);
	});

	test("passes on a problem the scene reports", () => {
		const { problems, send } = setup();
		send({ kit: "error", message: "Kit is not defined" });
		expect(problems).toEqual(["Kit is not defined"]);
	});

	test("ignores other windows, other messages, and anything after it stops", () => {
		const { frame, problems, stop, send } = setup();
		send({ kit: "ready" }, {});
		for (const data of [null, "ready", { kit: "other" }, { kit: "error" }]) {
			send(data);
		}
		stop();
		send({ kit: "ready" });
		expect(frame.sent).toEqual([]);
		expect(problems).toEqual([]);
	});
});

describe("useAnswerFrame", () => {
	afterEach(cleanup);

	test("answers a frame that says it is ready as soon as it enters the page", async () => {
		const host = new EventTarget();
		const sent: unknown[] = [];
		const window = { postMessage: (message: unknown) => sent.push(message) };
		const frame = { current: { contentWindow: window } };
		const scene = {
			current: { document: "<p>scene</p>", onProblem: () => undefined },
		};
		await renderHook(() => {
			useAnswerFrame(frame, scene, host);
			// The earliest a frame can speak: in the commit that puts its iframe in the page, before
			// React runs any passive effect.
			useLayoutEffect(() => {
				host.dispatchEvent(
					Object.assign(new Event("message"), {
						data: { kit: "ready" },
						source: window,
					}),
				);
			}, []);
		});
		expect(sent).toEqual([{ visual: "<p>scene</p>" }]);
	});
});
