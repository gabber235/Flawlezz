import { expect, test } from "bun:test";
import { SourceProblem } from "./page.ts";

test("a source problem is an error a catch can tell apart, with its words", () => {
	const problem = new SourceProblem("arXiv did not answer.");
	expect(problem).toBeInstanceOf(Error);
	expect(problem).toBeInstanceOf(SourceProblem);
	expect(problem.message).toBe("arXiv did not answer.");
	expect(new Error("other")).not.toBeInstanceOf(SourceProblem);
});
