import { expect, test } from "bun:test";
import { refuse } from "./refusal.ts";

test("a refusal is a failed result with the code and the reason", () => {
	expect(refuse("busy", "The tutor is still replying.")).toEqual({
		ok: false,
		error: { code: "busy", message: "The tutor is still replying." },
	});
});
