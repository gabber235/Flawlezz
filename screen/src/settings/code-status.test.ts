import { describe, expect, test } from "bun:test";
import { codeStatus } from "./CodeSettings.tsx";

describe("codeStatus", () => {
	test("says where running code stands, in a few words", () => {
		expect(codeStatus({ status: "unavailable", reason: "Needs a Mac" })).toBe(
			"Not on this computer",
		);
		expect(codeStatus({ status: "off", downloadBytes: 1 })).toBe("Off");
		expect(codeStatus({ status: "ready", languages: [] })).toBe("On");
		expect(
			codeStatus({
				status: "ready",
				languages: [{ image: "python:3.13-slim", bytes: 1 }],
			}),
		).toBe("On, 1 language");
		expect(
			codeStatus({
				status: "ready",
				languages: [
					{ image: "python:3.13-slim", bytes: 1 },
					{ image: "node:24", bytes: 1 },
				],
			}),
		).toBe("On, 2 languages");
	});

	test("a download shows how far it is, also before its size is known", () => {
		expect(codeStatus({ status: "downloading", done: 30, total: 120 })).toBe(
			"Getting ready, 25%",
		);
		expect(codeStatus({ status: "downloading", done: 0, total: 0 })).toBe(
			"Getting ready, 0%",
		);
	});
});
