import { describe, expect, test } from "bun:test";
import {
	type CodeResult,
	type Conversation,
	conversationId,
	emptyLibrary,
	factId,
	type Lesson,
	type Library,
	lessonId,
	type Message,
	materialId,
	messageId,
	regionId,
	type SearchSetup,
	teachingId,
	type Unit,
	unitId,
} from "@flawlezz/protocol";
import {
	codeRunNote,
	comingBackNote,
	deviceLine,
	lessonBrief,
	lessonSystemPrompt,
	libraryContext,
	ownRunText,
	padNote,
	setupLine,
	since,
	todayLine,
	tutorSystemPrompt,
} from "./tutor-voice.ts";

const minute = 60_000;

const ran = (fields: Partial<Extract<CodeResult, { ok: true }>> = {}) =>
	({
		ok: true,
		exit: 0,
		stdout: "",
		stderr: "",
		truncated: false,
		timedOut: false,
		millis: 40,
		...fields,
	}) as const;

const unit = (id: string, title: string, fields: Partial<Unit> = {}): Unit => ({
	id: unitId(id),
	title,
	summary: `${title} in short.`,
	region: regionId("r1"),
	needs: [],
	from: [{ material: materialId("m1"), where: "Page 1" }],
	...fields,
});

const lesson = (id: string, fields: Partial<Lesson> = {}): Lesson => ({
	id: lessonId(id),
	conversation: conversationId(`lesson-${id}`),
	title: `Lesson ${id}`,
	idea: unitId("u1"),
	why: "They are ready.",
	minutes: 15,
	status: { kind: "open" },
	startedAt: 0,
	...fields,
});

const message = (
	role: Message["role"],
	text: string,
	status: Message["status"] = "complete",
): Message => ({
	id: messageId(`${role}-${text}`),
	role,
	status,
	parts: [{ kind: "text", text }],
});

describe("since", () => {
	test("words a gap the way a person would, at each boundary", () => {
		const at = (minutes: number) => since(0, minutes * minute);

		expect(at(0)).toBe("a few minutes");
		expect(at(14)).toBe("a few minutes");
		expect(at(15)).toBe("15 minutes");
		expect(at(89)).toBe("89 minutes");
		expect(at(90)).toBe("2 hours");
		expect(at(35 * 60)).toBe("35 hours");
		expect(at(36 * 60)).toBe("2 days");
		expect(at(13 * 24 * 60)).toBe("13 days");
		expect(at(14 * 24 * 60)).toBe("2 weeks");
	});

	test("a time in the future reads as just now", () => {
		expect(since(10 * minute, 0)).toBe("a few minutes");
	});
});

describe("lines for the system prompt", () => {
	test("only the phone gets a device line", () => {
		expect(deviceLine("mac")).toBe("");
		expect(deviceLine("phone")).toStartWith(
			"\n\nThe learner is on their phone",
		);
	});

	test("today is written out in full", () => {
		expect(todayLine(new Date(2026, 10, 19, 12).getTime())).toBe(
			"\n\nToday is Thursday, 19 November 2026.",
		);
	});

	test("the search line names the engine, and warns only for DuckDuckGo", () => {
		const search = (using: SearchSetup["using"]): SearchSetup => ({
			chosen: "auto",
			using,
			engines: [
				{
					id: "brave",
					name: "Brave Search",
					needs: "key",
					ready: true,
					note: "",
				},
				{
					id: "duckduckgo",
					name: "DuckDuckGo",
					needs: "nothing",
					ready: true,
					note: "",
				},
			],
		});

		expect(setupLine(search("brave"))).toBe(
			"\n\nSet up: web search goes through Brave Search.",
		);
		expect(setupLine(search("duckduckgo"))).toStartWith(
			"\n\nSet up: web search goes through DuckDuckGo. It is free but can be blocked",
		);
		expect(setupLine(search("tavily"))).toBe(
			"\n\nSet up: web search goes through tavily.",
		);
	});

	test("the main chat and a lesson share how to teach, and only a lesson has its brief", () => {
		const prompt = lessonSystemPrompt("THE BRIEF");

		expect(prompt).toEndWith("THE BRIEF");
		expect(prompt).toContain("You are in a lesson now");
		expect(tutorSystemPrompt).not.toContain("You are in a lesson now");
		expect(prompt.split("\n\n")[0]).toBe(tutorSystemPrompt.split("\n\n")[0]);
	});
});

describe("libraryContext", () => {
	test("an empty library says nothing", () => {
		expect(libraryContext(emptyLibrary)).toBe("");
	});

	test("lists facts, agreed and refused teaching, and the waiting proposal", () => {
		const teaching = (
			id: string,
			rule: string,
			status: Library["teaching"][number]["status"],
		) => ({ id: teachingId(id), rule, why: "w", at: 0, status });
		const context = libraryContext({
			...emptyLibrary,
			facts: [{ id: factId("f1"), text: "Exam on 5 December", at: 0 }],
			teaching: [
				teaching("t1", "Picture first.", { kind: "adopted", at: 0 }),
				teaching("t2", "Fewer symbols.", { kind: "declined", at: 0 }),
				teaching("t3", "Slower.", { kind: "undone", at: 0 }),
				teaching("t4", "Older idea.", { kind: "dropped" }),
				teaching("t5", "More quizzes.", { kind: "proposed" }),
			],
		});

		expect(context).toContain(
			"What you remember about the learner:\n- Exam on 5 December",
		);
		expect(context).toContain(
			"follow them in every chat and lesson):\n- Picture first.",
		);
		expect(context).toContain(
			"(never propose these again):\n- Fewer symbols.\n- Slower.",
		);
		expect(context).toContain(
			'Waiting for their answer: you proposed "More quizzes.".',
		);
		expect(context).not.toContain("Older idea.");
	});

	test("says where reading each material stands", () => {
		const context = libraryContext({
			...emptyLibrary,
			materials: [
				{ status: "waiting" } as const,
				{ status: "reading", at: "Page 3", done: 2, total: 9 } as const,
				{ status: "read" } as const,
				{ status: "stopped", problem: "no model", done: 1, total: 9 } as const,
			].map((reading, i) => ({
				id: materialId(`m${i}`),
				name: `file${i}.pdf`,
				kind: "pdf" as const,
				extent: "9 pages",
				reading,
				cost: 0,
			})),
		});

		expect(context).toContain(
			[
				'- "file0.pdf", 9 pages: waiting to be read',
				'- "file1.pdf", 9 pages: being read, now at Page 3 (2 of 9 parts done)',
				'- "file2.pdf", 9 pages: read',
				'- "file3.pdf", 9 pages: reading stopped: no model',
			].join("\n"),
		);
	});

	test("draws the map by island and region, naming only ideas on the map as what an idea builds on", () => {
		const context = libraryContext({
			...emptyLibrary,
			regions: [
				{ id: regionId("r1"), name: "Averages", island: "Statistics" },
				{ id: regionId("r2"), name: "Spread", island: "Statistics" },
			],
			units: [
				unit("u1", "Mean"),
				unit("u2", "Variance", {
					region: regionId("r2"),
					needs: [unitId("u1"), unitId("u3")],
					from: [],
				}),
				unit("u3", "Mode", { aside: true }),
			],
			knowledge: {
				[unitId("u1")]: { state: "knows", evidence: "Explained it.", at: 0 },
			},
		});

		expect(context).toContain(
			[
				"Island Statistics:",
				" Region Averages:",
				"- Mean: Mean in short. [knows: Explained it.]",
				" Region Spread:",
				"- Variance: Variance in short. (builds on Mean) (not sourced)",
			].join("\n"),
		);
		expect(context).toContain(
			"Set aside by the learner (off the map; bring one back only when they ask): Mode",
		);
	});

	test("shows at most 200 ideas and says how many more there are", () => {
		const context = libraryContext({
			...emptyLibrary,
			regions: [{ id: regionId("r1"), name: "Many", island: "All" }],
			units: Array.from({ length: 203 }, (_, i) => unit(`u${i}`, `Idea ${i}`)),
		});

		expect(context).toContain("- Idea 199:");
		expect(context).not.toContain("- Idea 200:");
		expect(context).toContain("(3 more ideas not shown)");
	});

	test("lists the last 12 lessons with how each stands", () => {
		const lessons = [
			...Array.from({ length: 10 }, (_, i) => lesson(`old${i}`)),
			lesson("a", { status: { kind: "stopped", at: 0 } }),
			lesson("b", {
				status: {
					kind: "finished",
					learned: [],
					summary: "They can.",
					noticed: "Pictures help.",
				},
			}),
			lesson("c", {
				status: { kind: "finished", learned: [], summary: "Done." },
			}),
		];
		const context = libraryContext({ ...emptyLibrary, lessons });

		expect(context).not.toContain("Lesson old0");
		expect(context).toContain('- "Lesson old1" (15 min): open now');
		expect(context).toContain(
			[
				'- "Lesson a" (15 min): paused halfway, can be continued',
				'- "Lesson b" (15 min): finished: They can. You noticed: Pictures help.',
				'- "Lesson c" (15 min): finished: Done.',
			].join("\n"),
		);
	});
});

describe("lessonBrief", () => {
	const library: Library = {
		...emptyLibrary,
		units: [
			unit("u1", "Sample mean", { needs: [unitId("u2"), unitId("gone")] }),
			unit("u2", "Mean"),
		],
	};

	test("names the idea, what it builds on, and the material to teach from", () => {
		expect(lessonBrief(library, lesson("l1"), "Page 1: text")).toBe(
			[
				'This lesson: "Lesson l1", about 15 minutes.',
				"Why now: They are ready.",
				"The idea: Sample mean. Sample mean in short.",
				"It builds on: Mean.",
				"Their material on it:\nPage 1: text",
			].join("\n"),
		);
	});

	test("without material or a known idea, says to teach from what it knows", () => {
		expect(
			lessonBrief(library, lesson("l1", { idea: unitId("missing") }), ""),
		).toBe(
			[
				'This lesson: "Lesson l1", about 15 minutes.',
				"Why now: They are ready.",
				"There is no material on it; teach from what you know, and say where you are less sure.",
			].join("\n"),
		);
	});
});

describe("code notes", () => {
	test("a run says how it ended, shows the files, and leaves out empty output", () => {
		expect(
			codeRunNote(
				"mean",
				"run",
				{ "main.py": "print(1)\n" },
				ran({ stdout: "1\n" }),
			),
		).toBe(
			[
				'(I ran my code in "mean": it exited 0 after 40 ms.',
				"main.py:\n```\nprint(1)\n```",
				"Output:\n```\n1\n```)",
			].join("\n"),
		);
	});

	test("a check passes on exit 0 and fails otherwise", () => {
		const note = (exit: number) =>
			codeRunNote(
				"mean",
				"check",
				{ "a.py": "" },
				ran({ exit, stderr: "bad" }),
			);

		expect(note(0)).toStartWith(
			'(I pressed Check in "mean": the check passed after 40 ms.',
		);
		expect(note(1)).toStartWith(
			'(I pressed Check in "mean": the check failed (exit 1) after 40 ms.',
		);
		expect(note(1)).toEndWith("Errors:\n```\nbad\n```)");
	});

	test("a run stopped at its limit, and a run that could not start, say so", () => {
		expect(
			codeRunNote(
				"mean",
				"check",
				{ "a.py": "x" },
				ran({ exit: null, timedOut: true, millis: 20_000 }),
			),
		).toStartWith(
			'(I pressed Check in "mean": it was stopped at its time limit after 20000 ms.',
		);
		expect(
			codeRunNote(
				"mean",
				"run",
				{ "a.py": "x" },
				{ ok: false, error: "no image" },
			),
		).toBe(
			'(I ran my code in "mean", but it could not run: no image\na.py:\n```\nx\n```)',
		);
	});

	test("cuts long files and output and says where", () => {
		const note = codeRunNote(
			"big",
			"run",
			{ "a.py": "x".repeat(7000) },
			ran({ stdout: "y".repeat(4000) }),
		);

		expect(note).toContain(`${"x".repeat(6000)}\n… (cut)\n\`\`\``);
		expect(note).not.toContain("x".repeat(6001));
		expect(note).toContain(`${"y".repeat(3000)}\n… (cut)\n\`\`\``);
		expect(note).not.toContain("y".repeat(3001));
	});

	test("the tutor's own run reads back its ending and output", () => {
		expect(ownRunText(ran({ stdout: "4.5", stderr: "warn" }))).toBe(
			"It exited 0 after 40 ms.\nOutput:\n```\n4.5\n```\nErrors:\n```\nwarn\n```",
		);
		expect(ownRunText(ran({ exit: null, timedOut: true }))).toBe(
			"It was stopped at its time limit after 40 ms.",
		);
		expect(ownRunText({ ok: false, error: "no sandbox" })).toBe(
			"It could not run: no sandbox",
		);
		expect(ownRunText(ran({ stdout: "z".repeat(9000) }))).toContain(
			`${"z".repeat(8000)}\n… (cut)`,
		);
	});
});

describe("padNote", () => {
	test("new typed lines come numbered", () => {
		expect(
			padNote("solve", ["x^2 = 4", "x = 2"], "none", {
				lines: true,
				drawing: false,
			}),
		).toBe(
			'(I sent my working from the pad "solve": I typed these lines, in LaTeX:\n1. x^2 = 4\n2. x = 2)',
		);
	});

	test("unchanged lines and handwriting are said to be as before, without repeating them", () => {
		expect(
			padNote("solve", ["x = 2"], "pictured", { lines: false, drawing: false }),
		).toBe(
			'(I sent my working from the pad "solve": my handwriting is as before; my typed lines are as before.)',
		);
	});

	test("says how the handwriting changed, by what the tutor can see", () => {
		const drawn = (hand: "none" | "pictured" | "unseen") =>
			padNote("p", [], hand, { lines: false, drawing: true });

		expect(drawn("pictured")).toBe(
			'(I sent my working from the pad "p": my handwriting is in the picture.)',
		);
		expect(drawn("none")).toBe(
			'(I sent my working from the pad "p": I wiped my handwriting off.)',
		);
		expect(drawn("unseen")).toContain("your model cannot see pictures");
	});

	test("removed lines are said to be removed", () => {
		expect(padNote("p", [], "none", { lines: true, drawing: false })).toBe(
			'(I sent my working from the pad "p": I removed my typed lines.)',
		);
	});
});

describe("comingBackNote", () => {
	const last = (messages: Message[], timestamps: number[]) => ({
		conversation: { id: conversationId("main"), messages } as Conversation,
		transcript: timestamps.map((timestamp) => ({ timestamp })),
	});

	test("with no chat before, says only that the app opened", () => {
		expect(comingBackNote(undefined, 0)).toBe("(I opened the app again.)");
	});

	test("says how long ago and how the last chat ended, last 8 finished messages", () => {
		const messages = [
			...Array.from({ length: 9 }, (_, i) => message("learner", `m${i}`)),
			message("tutor", "  "),
			message("tutor", "half", "streaming"),
			message("tutor", "Bye!"),
		];

		expect(
			comingBackNote(
				last(messages, [0, 3 * minute]),
				3 * minute + 3 * 60 * minute,
			),
		).toBe(
			[
				"(I opened the app again. We last talked 3 hours ago. The end of our last chat:",
				...Array.from({ length: 7 }, (_, i) => `Me: m${i + 2}`),
				"You: Bye!)",
			].join("\n"),
		);
	});

	test("cuts each message to 400 characters", () => {
		expect(
			comingBackNote(last([message("tutor", "x".repeat(500))], []), 0),
		).toBe(
			`(I opened the app again. The end of our last chat:\nYou: ${"x".repeat(400)})`,
		);
	});
});
