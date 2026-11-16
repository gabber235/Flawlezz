import { describe, expect, test } from "bun:test";
import type { HeardSum } from "@flawlezz/protocol";
import { followSums, latestOnly, newestSum } from "./sums.ts";
import { noop } from "../noop.ts";

const sum = (id: string, expression: string, value: string): HeardSum => ({
	id,
	expression,
	value,
});

describe("followSums", () => {
	test("a new sum joins at the end and gets attention", () => {
		const one = followSums([], [sum("a", "27 × 3", "81")], 1);
		const two = followSums(
			one,
			[sum("a", "27 × 3", "81"), sum("b", "81 + 4", "85")],
			2,
		);
		expect(two.map((s) => s.sum.id)).toEqual(["a", "b"]);
		expect(newestSum(two)).toBe("b");
	});

	test("a correction updates in place, bumps its version and takes attention back", () => {
		const start = followSums(
			[],
			[sum("a", "1200 − 8", "1192"), sum("b", "2 × 2", "4")],
			1,
		);
		const fixed = followSums(
			start,
			[sum("a", "1200 − 875", "325"), sum("b", "2 × 2", "4")],
			2,
		);
		expect(fixed.map((s) => [s.sum.id, s.sum.value, s.version])).toEqual([
			["a", "325", 1],
			["b", "4", 0],
		]);
		expect(newestSum(fixed)).toBe("a");
	});

	test("an unchanged sum keeps its version", () => {
		const start = followSums([], [sum("a", "2 × 2", "4")], 1);
		expect(followSums(start, [sum("a", "2 × 2", "4")], 2)[0]).toMatchObject({
			version: 0,
			touched: 1,
		});
	});

	test("a sum the engine let go stays to fade, and comes back if it returns", () => {
		const start = followSums(
			[],
			[sum("a", "2 × 2", "4"), sum("b", "3 + 3", "6")],
			1,
		);
		const gone = followSums(start, [sum("b", "3 + 3", "6")], 2);
		expect(gone.map((s) => [s.sum.id, s.leaving])).toEqual([
			["a", true],
			["b", false],
		]);
		expect(newestSum(gone)).toBe("b");
		expect(
			followSums(gone, [sum("a", "2 × 2", "4"), sum("b", "3 + 3", "6")], 3)[0]
				?.leaving,
		).toBe(false);
	});
});

describe("latestOnly", () => {
	test("sends one at a time and skips texts superseded meanwhile", async () => {
		const sent: string[] = [];
		let release: () => void = noop;
		const sender = latestOnly(async (text: string) => {
			sent.push(text);
			await new Promise<void>((resolve) => {
				release = resolve;
			});
		});
		sender.push("so");
		sender.push("so twelve");
		sender.push("so twelve hundred");
		expect(sent).toEqual(["so"]);
		release();
		await new Promise((resolve) => setTimeout(resolve, 0));
		expect(sent).toEqual(["so", "so twelve hundred"]);
		const flushed = sender.flush();
		release();
		await flushed;
		expect(sent).toEqual(["so", "so twelve hundred"]);
	});

	test("a failed send does not stop later ones", async () => {
		const sent: string[] = [];
		const sender = latestOnly((text: string) => {
			sent.push(text);
			return text === "a"
				? Promise.reject(new Error("refused"))
				: Promise.resolve();
		});
		sender.push("a");
		await sender.flush();
		sender.push("b");
		await sender.flush();
		expect(sent).toEqual(["a", "b"]);
	});
});
