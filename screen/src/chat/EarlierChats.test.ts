// biome-ignore-all lint/style/useFilenamingConvention: the test is named after EarlierChats.tsx, the component it tests
import { describe, expect, test } from "bun:test";
import { chatDay } from "./EarlierChats.tsx";

describe("naming the day of an earlier chat", () => {
	const now = new Date(2026, 10, 12, 9, 0).getTime();

	test("today and yesterday by name, other days by date, the year only when it differs", () => {
		expect(chatDay(new Date(2026, 10, 12, 1, 0).getTime(), now)).toBe("Today");
		expect(chatDay(new Date(2026, 10, 11, 23, 30).getTime(), now)).toBe(
			"Yesterday",
		);
		expect(chatDay(new Date(2026, 10, 9, 12, 0).getTime(), now)).toBe(
			"Monday 9 November",
		);
		expect(chatDay(new Date(2025, 10, 9, 12, 0).getTime(), now)).toBe(
			"Sunday 9 November 2025",
		);
	});
});
