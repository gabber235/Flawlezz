import { describe, expect, test } from "bun:test";
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import type { Listening } from "@flawlezz/protocol";
import type { Context, TutorModel } from "./model.ts";
import {
	computeSums,
	digitize,
	eagerSums,
	localExpression,
	type WrittenSum,
} from "./sums.ts";
import { defined } from "./test-support.ts";

/** A model's stream that gives `events` and ends. */
async function* streamed<T>(...events: T[]): AsyncGenerator<T> {
	yield* events;
}

const local = (words: string) => {
	const expr = localExpression(words);
	return expr ? computeSums([{ id: "s1", expr }]).map((sum) => sum.value) : [];
};

describe("local sums", () => {
	test.each([
		["twenty seven times three", "81"],
		["twelve hundred minus eight", "1192"],
		["twelve hundred minus eight... minus eight hundred seventy five", "325"],
		["twenty seven times three, no wait, times four", "108"],
		["fifteen percent of eighty", "12"],
		["three hundred and sixty divided by twelve", "30"],
		["ten plus five plus three", "18"],
		["zevenentwintig keer drie", "81"],
	])("%s gives %s", (words, value) => {
		expect(local(words)).toEqual([value]);
	});

	test("talk without arithmetic gives none", () => {
		expect(local("I read chapter three yesterday")).toEqual([]);
	});
});

describe("computeSums", () => {
	test("computes units, money and references, readable, and leaves out what does not compute", () => {
		expect(
			computeSums([
				{ id: "s1", expr: "2.5 h * 60 km/h", label: "distance" },
				{ id: "s2", expr: "s1 / 2" },
				{ id: "s3", expr: "€12.5 * 3" },
				{ id: "s4", expr: "12 km / 1 h" },
				{ id: "s5", expr: "1200 - " },
				{ id: "s6", expr: "import({ x: 1 }, {})" },
			]),
		).toEqual([
			{
				id: "s1",
				expression: "2.5 h × 60 km/h",
				value: "150 km",
				label: "distance",
			},
			{ id: "s2", expression: "150 km ÷ 2", value: "75 km" },
			{ id: "s3", expression: "€12.5 × 3", value: "€ 37.50" },
			{ id: "s4", expression: "12 km ÷ 1 h", value: "12 km / h" },
		]);
	});
});

describe("unit conversions", () => {
	test("a result is shown in the unit the learner asks for", () => {
		expect(
			computeSums([
				{ id: "s1", expr: "64 kB / (10 Gb/s) + 200 ms", label: "total time" },
				{ id: "s2", expr: "64 kB / s1 to Mb/s", label: "throughput" },
			]).at(-1),
		).toEqual({
			id: "s2",
			expression: "64 kB ÷ 200.051 ms in Mb/s",
			value: "2.55934 Mb / s",
			label: "throughput",
		});
	});
});

describe("digitize", () => {
	test.each([
		["three hundred and sixty", "360"],
		["twelve point five", "12.5"],
		["2.62 Mb/s", "2.62 Mb/s"],
		["three hundred kB/s", "300 kB/s"],
		["about 64 kB", "about 64 kB"],
		["six thousand", "6000"],
	])("%s gives %s", (text, digits) => {
		expect(digitize(text)).toBe(digits);
	});
});

/** A sums model that replies when the test says so, recording the prompt of each call. */
function heldModel() {
	const prompts: string[] = [];
	const waiting: ((sums: WrittenSum[]) => void)[] = [];
	const model: TutorModel = (context: Context) =>
		(async function* () {
			prompts.push(String(defined(context.messages[0]).content));
			const sums = await new Promise<WrittenSum[]>((resolve) =>
				waiting.push(resolve),
			);
			const message = fauxAssistantMessage(
				fauxToolCall("show_sums", {
					sums: sums.map((s) => ({ label: "", ...s })),
				}),
				{ stopReason: "toolUse" },
			);
			yield { type: "done" as const, reason: "toolUse" as const, message };
		})();
	return {
		model,
		prompts,
		reply: (sums: WrittenSum[]) => defined(waiting.shift())(sums),
	};
}

const settle = () => new Promise((resolve) => setTimeout(resolve, 0));

describe("eager sums", () => {
	test("one call in flight, the newest words next, each reply replacing the sums with stable ids", async () => {
		const { model, prompts, reply } = heldModel();
		const seen: Listening[] = [];
		const sums = eagerSums({
			models: () => [model],
			onChange: (listening) => seen.push(listening),
		});

		sums.hear("twelve crates");
		sums.hear("twelve crates of nine");
		sums.hear("twelve crates of nine, no, eleven");
		await settle();
		expect(prompts).toHaveLength(1);
		reply([{ id: "s1", expr: "12 * 9", label: "crates" }]);
		await settle();
		expect(prompts).toHaveLength(2);
		expect(prompts[1]).toContain('"twelve crates of nine, no, eleven"');
		expect(prompts[1]).toContain("s1: crates = 12 * 9");
		reply([{ id: "s1", expr: "11 * 9", label: "crates" }]);
		await settle();

		expect(sums.listening).toEqual({
			words: "twelve crates of nine, no, eleven",
			sums: [{ id: "s1", expression: "11 × 9", value: "99", label: "crates" }],
		});
		expect(
			seen.map((l) => l.sums.map((s) => `${s.id}=${s.value}`).join()),
		).toEqual(["", "", "", "s1=108", "s1=99"]);
	});

	test("the local sum shows at once and the model's reply for the same sum keeps its id", async () => {
		const { model, prompts, reply } = heldModel();
		const sums = eagerSums({
			models: () => [model],
			onChange: () => undefined,
		});

		sums.hear("twelve hundred minus eight");
		expect(sums.listening.sums).toEqual([
			{ id: "s1", expression: "1200 − 8", value: "1192" },
		]);
		sums.hear("twelve hundred minus eight hundred seventy five");
		expect(sums.listening.sums).toEqual([
			{ id: "s1", expression: "1200 − 875", value: "325" },
		]);
		await settle();
		reply([{ id: "s1", expr: "1200 - 8", label: "left" }]);
		await settle();
		// The reply was for older words: its sum is corrected by the local one, keeping id and label.
		expect(sums.listening.sums).toEqual([
			{ id: "s1", expression: "1200 − 875", value: "325", label: "left" },
		]);
		expect(prompts[1]).toContain("s1: left = 1200 - 875");
		reply([{ id: "s1", expr: "1200 - 875", label: "left" }]);
		await settle();
		expect(sums.listening.sums).toEqual([
			{ id: "s1", expression: "1200 − 875", value: "325", label: "left" },
		]);
	});

	test("a failing model hands over to the next, and a stopped turn changes nothing more", async () => {
		const failing: TutorModel = () =>
			streamed({
				type: "error" as const,
				reason: "error" as const,
				error: fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "down",
				}),
			});
		const { model, reply } = heldModel();
		const seen: Listening[] = [];
		const sums = eagerSums({
			models: () => [failing, model],
			onChange: (listening) => seen.push(listening),
		});

		sums.hear("half of ninety kilometres");
		await settle();
		reply([{ id: "s1", expr: "90 km / 2", label: "half" }]);
		await settle();
		expect(sums.listening.sums.map((s) => s.value)).toEqual(["45 km"]);

		sums.hear("half of ninety kilometres and a third");
		sums.stop();
		await settle();
		const count = seen.length;
		sums.hear("more words");
		expect(seen.length).toBe(count);
	});

	test("a model that answers in words with a JSON object still counts", async () => {
		const model: TutorModel = () =>
			streamed({
				type: "done" as const,
				reason: "stop" as const,
				message: fauxAssistantMessage(
					fauxText(
						'Here: {"sums":[{"id":"s1","expr":"3 * 4","label":"area"}]}',
					),
				),
			});
		const sums = eagerSums({
			models: () => [model],
			onChange: () => undefined,
		});
		sums.hear("three metres by four");
		await settle();
		await settle();
		expect(sums.listening.sums).toEqual([
			{ id: "s1", expression: "3 × 4", value: "12", label: "area" },
		]);
	});
});
