import { describe, expect, test } from "bun:test";
import { searchEngineIds } from "./setup.ts";

describe("search engines", () => {
	test("each engine is listed once, in the order auto tries them", () => {
		expect(new Set(searchEngineIds).size).toBe(searchEngineIds.length);
		expect(searchEngineIds.at(-1)).toBe("duckduckgo");
	});
});
