import { expect, spyOn, test } from "bun:test";
import { logProblem } from "./log.ts";

test("problems go to stderr with every part, never to stdout", () => {
	const errors = spyOn(console, "error").mockImplementation(() => undefined);
	const logs = spyOn(console, "log").mockImplementation(() => undefined);
	try {
		const cause = new Error("disk full");
		logProblem("could not save chat:", cause, 42);
		expect(errors.mock.calls).toEqual([["could not save chat:", cause, 42]]);
		expect(logs).not.toHaveBeenCalled();
	} finally {
		errors.mockRestore();
		logs.mockRestore();
	}
});
