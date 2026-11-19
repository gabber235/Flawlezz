import { describe, expect, test } from "bun:test";
import type { ToolCall } from "@earendil-works/pi-ai";
import { materialId, type SourcePart } from "@flawlezz/protocol";
import type { Page } from "./page.ts";
import type { OpenSources } from "./sources.ts";
import {
	defined,
	offlineSources,
	testAi,
	testLibrary,
} from "./test-support.ts";
import {
	closeVisualTool,
	editMapTool,
	finishLessonTool,
	markAnswerTool,
	noteKnowledgeTool,
	quoteTool,
	readMaterialTool,
	rememberTool,
	runCodeTool,
	runToolCall,
	showMapTool,
	showPadTool,
	showVisualTool,
	showWorkspaceTool,
	sourceTools,
	startLessonTool,
	type TutorTool,
	teachingTools,
} from "./tutor-tools.ts";

const library = async () => testLibrary((await testAi()).ai);

/** A tool whose callback records what it was given and answers `reply`. */
function recording<T>(
	make: (callback: (value: T) => string) => TutorTool,
	reply = "Done.",
) {
	const seen: T[] = [];
	const tool = make((value) => {
		seen.push(value);
		return reply;
	});
	return { tool, seen };
}

const call = (name: string, args: unknown): ToolCall => ({
	type: "toolCall",
	id: "c1",
	name,
	arguments: args as ToolCall["arguments"],
});

const workspace = {
	name: "mean-of-a-list",
	title: "The mean",
	language: "Python",
	image: "python:3.13-slim",
	files: { "main.py": "print(1)" },
	run: ["python3", "main.py"],
};

const ownRun = {
	language: "Python",
	image: "python:3.13-slim",
	files: { "sim.py": "print(2)" },
	command: ["python3", "sim.py"],
};

describe("invalid arguments", () => {
	test("say which argument is wrong, so the model can fix it", () => {
		const { tool, seen } = recording(showVisualTool);

		expect(tool.run({ name: "dice", title: "", code: "x" })).toBe(
			"Not done: title must not have fewer than 1 characters.",
		);
		expect(tool.run({ name: "Dice!", title: "t", code: "x" })).toStartWith(
			"Not done: name must match pattern",
		);
		expect(seen).toEqual([]);
	});

	test("name the place inside lists and file maps", () => {
		const finish = recording(finishLessonTool).tool;
		const show = recording(showWorkspaceTool).tool;

		expect(finish.run({ learned: ["Mean", ""], summary: "s" })).toBe(
			"Not done: learned[1] must not have fewer than 1 characters.",
		);
		expect(
			show.run({ ...workspace, files: { "main.py": "x".repeat(50_001) } }),
		).toBe(
			'Not done: files["main.py"] must not have more than 50000 characters.',
		);
	});

	test("missing arguments and a non object are refused without calling back", () => {
		const { tool, seen } = recording(showMapTool);

		expect(tool.run({})).toStartWith("Not done: must have required properties");
		expect(tool.run(null)).toBe("Not done: must be object.");
		expect(tool.run("ideas")).toBe("Not done: must be object.");
		expect(seen).toEqual([]);
	});
});

describe("note_knowledge", () => {
	test("adds a new idea to the map and notes where the learner stands", async () => {
		const lib = await library();
		const tool = noteKnowledgeTool(lib);

		expect(
			tool.run({
				idea: "Sample mean",
				state: "partly",
				evidence: "Averaged the dice but forgot to divide.",
				region: "Averages",
				island: "Statistics",
			}),
		).toBe('Added "Sample mean" to the map and noted it.');

		const [unit] = lib.library.units;
		expect(unit?.title).toBe("Sample mean");
		expect(lib.library.regions.map((r) => [r.name, r.island])).toEqual([
			["Averages", "Statistics"],
		]);
		expect(lib.library.knowledge[defined(unit).id]).toMatchObject({
			state: "partly",
			evidence: "Averaged the dice but forgot to divide.",
		});
	});

	test("a known idea, named in other case and spacing, is noted, not added again", async () => {
		const lib = await library();
		const tool = noteKnowledgeTool(lib);
		tool.run({ idea: "Sample mean", state: "not-yet", evidence: "Guessed." });

		expect(
			tool.run({
				idea: "  sample MEAN ",
				state: "knows",
				evidence: "Explained it in their own words.",
			}),
		).toBe('Noted for "Sample mean".');
		expect(lib.library.units).toHaveLength(1);
		expect(Object.values(lib.library.knowledge)).toMatchObject([
			{ state: "knows", evidence: "Explained it in their own words." },
		]);
	});

	test("a new idea without a region goes to the conversation's region", async () => {
		const lib = await library();
		noteKnowledgeTool(lib).run({
			idea: "Variance",
			state: "knows",
			evidence: "Said it.",
			region: "",
		});

		expect(lib.library.regions.map((r) => r.name)).toEqual([
			"From our conversation",
		]);
	});

	test("refuses an unknown state and a blank idea, leaving the map alone", async () => {
		const lib = await library();
		const tool = noteKnowledgeTool(lib);

		expect(
			tool.run({ idea: "Mean", state: "maybe", evidence: "Said it." }),
		).toStartWith("Not done: state");
		expect(
			tool.run({ idea: "   ", state: "knows", evidence: "Said it." }),
		).toStartWith("Not done: idea");
		expect(
			tool.run({ idea: "Mean", state: "knows", evidence: " " }),
		).toStartWith("Not done: evidence");
		expect(
			tool.run({ idea: "x".repeat(121), state: "knows", evidence: "e" }),
		).toBe("Not done: idea must not have more than 120 characters.");
		expect(lib.library.units).toEqual([]);
		expect(lib.library.knowledge).toEqual({});
	});
});

describe("edit_map", () => {
	test("applies changes and says so", async () => {
		const lib = await library();
		noteKnowledgeTool(lib).run({ idea: "Mean", state: "knows", evidence: "e" });

		expect(
			editMapTool(lib).run({
				changes: [{ op: "rename", idea: "Mean", to: "Average" }],
			}),
		).toBe("Done: the map changed.");
		expect(lib.library.units.map((u) => u.title)).toEqual(["Average"]);
	});

	test("a change that cannot apply leaves every earlier one undone and says why", async () => {
		const lib = await library();
		noteKnowledgeTool(lib).run({ idea: "Mean", state: "knows", evidence: "e" });
		const before = lib.library;

		const answer = editMapTool(lib).run({
			changes: [
				{ op: "rename", idea: "Mean", to: "Average" },
				{ op: "rename", idea: "Median", to: "Middle" },
			],
		});

		expect(answer).toStartWith("Nothing changed: ");
		expect(answer).toContain("Median");
		expect(lib.library).toBe(before);
	});

	test("refuses no changes, too many, and an unknown operation", async () => {
		const lib = await library();
		const tool = editMapTool(lib);
		const rename = { op: "rename", idea: "a", to: "b" };
		const before = lib.library;

		expect(tool.run({ changes: [] })).toBe(
			"Not done: changes must not have fewer than 1 items.",
		);
		expect(tool.run({ changes: new Array(61).fill(rename) })).toBe(
			"Not done: changes must not have more than 60 items.",
		);
		expect(tool.run({ changes: [{ op: "explode", idea: "a" }] })).toStartWith(
			"Not done: changes[0]",
		);
		expect(lib.library).toBe(before);
	});
});

describe("remember", () => {
	test("keeps a fact once, trimmed, however often it is said", async () => {
		const lib = await library();
		const tool = rememberTool(lib);

		expect(tool.run({ fact: " Exam on 5 December " })).toBe("Kept.");
		expect(tool.run({ fact: "exam on 5 december" })).toBe("Kept.");
		expect(lib.library.facts.map((f) => f.text)).toEqual([
			"Exam on 5 December",
		]);
	});

	test("refuses a blank or too long fact", async () => {
		const lib = await library();
		const tool = rememberTool(lib);

		expect(tool.run({ fact: "" })).toStartWith("Not done: fact");
		expect(tool.run({ fact: "  \n " })).toStartWith("Not done: fact");
		expect(tool.run({ fact: "x".repeat(201) })).toBe(
			"Not done: fact must not have more than 200 characters.",
		);
		expect(lib.library.facts).toEqual([]);
	});
});

describe("teaching changes", () => {
	const tools = () => {
		const proposed: unknown[] = [];
		const answered: unknown[] = [];
		const [propose, answer] = teachingTools(
			(change) => {
				proposed.push(change);
				return "Proposed.";
			},
			(given) => {
				answered.push(given);
				return "Settled.";
			},
		);
		return {
			propose: defined(propose),
			answer: defined(answer),
			proposed,
			answered,
		};
	};

	test("are named for the model and pass checked arguments on", () => {
		const { propose, answer, proposed, answered } = tools();

		expect([propose.tool.name, answer.tool.name]).toEqual([
			"propose_teaching_change",
			"answer_teaching_change",
		]);
		expect(
			propose.run({ rule: "Picture first.", why: "It clicked twice." }),
		).toBe("Proposed.");
		expect(answer.run({ answer: "adopt", rule: "Picture always first." })).toBe(
			"Settled.",
		);
		expect(answer.run({ answer: "decline" })).toBe("Settled.");
		expect(proposed).toEqual([
			{ rule: "Picture first.", why: "It clicked twice." },
		]);
		expect(answered).toEqual([
			{ answer: "adopt", rule: "Picture always first." },
			{ answer: "decline" },
		]);
	});

	test("refuse a proposal without a reason, an answer that is not yes or no, and a blank rewording", () => {
		const { propose, answer, proposed, answered } = tools();

		expect(propose.run({ rule: "Picture first." })).toStartWith("Not done:");
		expect(propose.run({ rule: " ", why: "w" })).toStartWith("Not done: rule");
		expect(answer.run({ answer: "maybe" })).toStartWith("Not done: answer");
		expect(answer.run({ answer: "adopt", rule: "" })).toStartWith(
			"Not done: rule",
		);
		expect(answer.run({ answer: "adopt", rule: "   " })).toStartWith(
			"Not done: rule",
		);
		expect(proposed).toEqual([]);
		expect(answered).toEqual([]);
	});
});

describe("lessons", () => {
	const plan = {
		idea: "Sample mean",
		title: "Where sample averages land",
		why: "They can average already.",
		minutes: 15,
	};

	test("start_lesson passes the plan on and answers what starting said", async () => {
		const seen: unknown[] = [];
		const tool = startLessonTool((given) => {
			seen.push(given);
			return Promise.resolve("Started.");
		});

		expect(await tool.run(plan)).toBe("Started.");
		expect(seen).toEqual([plan]);
	});

	test("start_lesson keeps to 5 to 60 whole minutes and a real title", async () => {
		const seen: unknown[] = [];
		const tool = startLessonTool((given) => {
			seen.push(given);
			return Promise.resolve("Started.");
		});

		expect(await tool.run({ ...plan, minutes: 5 })).toBe("Started.");
		expect(await tool.run({ ...plan, minutes: 60 })).toBe("Started.");
		expect(await tool.run({ ...plan, minutes: 4 })).toBe(
			"Not done: minutes must be >= 5.",
		);
		expect(await tool.run({ ...plan, minutes: 61 })).toStartWith(
			"Not done: minutes",
		);
		expect(await tool.run({ ...plan, minutes: 12.5 })).toBe(
			"Not done: minutes must be integer.",
		);
		expect(await tool.run({ ...plan, title: "  " })).toStartWith(
			"Not done: title",
		);
		expect(await tool.run({ ...plan, idea: "\t" })).toStartWith(
			"Not done: idea",
		);
		expect(seen).toHaveLength(2);
	});

	test("finish_lesson passes what was learned on, with or without a note", () => {
		const { tool, seen } = recording(finishLessonTool, "Finished.");

		expect(tool.run({ learned: ["Sample mean"], summary: "They can." })).toBe(
			"Finished.",
		);
		expect(
			tool.run({
				learned: ["Sample mean"],
				summary: "They can.",
				noticed: "The picture made it click.",
			}),
		).toBe("Finished.");
		expect(seen).toEqual([
			{ learned: ["Sample mean"], summary: "They can." },
			{
				learned: ["Sample mean"],
				summary: "They can.",
				noticed: "The picture made it click.",
			},
		]);
	});

	test("finish_lesson refuses nothing learned, more than 12 ideas, and a blank summary", () => {
		const { tool, seen } = recording(finishLessonTool);

		expect(tool.run({ learned: [], summary: "s" })).toBe(
			"Not done: learned must not have fewer than 1 items.",
		);
		expect(tool.run({ learned: new Array(13).fill("a"), summary: "s" })).toBe(
			"Not done: learned must not have more than 12 items.",
		);
		expect(tool.run({ learned: ["a"], summary: " " })).toStartWith(
			"Not done: summary",
		);
		expect(tool.run({ learned: ["a"], summary: "s", noticed: "" })).toStartWith(
			"Not done: noticed",
		);
		expect(seen).toEqual([]);
	});
});

describe("things shown beside the chat", () => {
	test("show_map passes 1 to 12 ideas on", () => {
		const { tool, seen } = recording(showMapTool, "Shown.");

		expect(tool.run({ ideas: ["Mean"], title: "You skipped two steps" })).toBe(
			"Shown.",
		);
		expect(tool.run({ ideas: [], title: "t" })).toStartWith("Not done: ideas");
		expect(
			tool.run({ ideas: new Array(13).fill("a"), title: "t" }),
		).toStartWith("Not done: ideas");
		expect(tool.run({ ideas: ["Mean"], title: " " })).toStartWith(
			"Not done: title",
		);
		expect(seen).toEqual([{ ideas: ["Mean"], title: "You skipped two steps" }]);
	});

	test("show_visual takes a short lowercase name, a title and code", () => {
		const { tool, seen } = recording(showVisualTool, "Shown.");
		const visual = {
			name: "dice-averages",
			title: "Dice",
			code: "Kit.scene({})",
		};

		expect(tool.run(visual)).toBe("Shown.");
		expect(tool.run({ ...visual, name: "a".repeat(40) })).toBe("Shown.");
		expect(tool.run({ ...visual, name: "a".repeat(41) })).toStartWith(
			"Not done: name",
		);
		expect(tool.run({ ...visual, name: "" })).toStartWith("Not done: name");
		expect(tool.run({ ...visual, name: "dice_averages" })).toStartWith(
			"Not done: name",
		);
		expect(tool.run({ ...visual, code: "" })).toStartWith("Not done: code");
		expect(tool.run({ ...visual, code: "x".repeat(30_001) })).toStartWith(
			"Not done: code",
		);
		expect(seen).toHaveLength(2);
	});

	test("mark_answer takes spot-on or close, never a wrong verdict", () => {
		const { tool, seen } = recording(markAnswerTool, "Marked.");

		expect(tool.run({ ask: "guess", verdict: "spot-on" })).toBe("Marked.");
		expect(tool.run({ ask: "guess", verdict: "close" })).toBe("Marked.");
		expect(tool.run({ ask: "guess", verdict: "wrong" })).toStartWith(
			"Not done: verdict",
		);
		expect(tool.run({ ask: "", verdict: "close" })).toStartWith(
			"Not done: ask",
		);
		expect(seen).toEqual([
			{ ask: "guess", verdict: "spot-on" },
			{ ask: "guess", verdict: "close" },
		]);
	});

	test("show_pad opens blank or with up to 20 lines", () => {
		const { tool, seen } = recording(showPadTool, "Shown.");
		const pad = { name: "solve-quadratic", title: "Solve for x" };

		expect(tool.run({ ...pad, lines: [] })).toBe("Shown.");
		expect(tool.run({ ...pad, lines: ["x^2 = 4", ""] })).toBe("Shown.");
		expect(tool.run({ ...pad, lines: new Array(21).fill("x") })).toStartWith(
			"Not done: lines",
		);
		expect(tool.run({ ...pad, lines: ["x".repeat(2001)] })).toStartWith(
			"Not done: lines[0]",
		);
		expect(tool.run(pad)).toStartWith("Not done:");
		expect(seen).toEqual([
			{ ...pad, lines: [] },
			{ ...pad, lines: ["x^2 = 4", ""] },
		]);
	});

	test("close_visual passes the name on", () => {
		const { tool, seen } = recording(closeVisualTool, "Closed.");

		expect(tool.run({ name: "map" })).toBe("Closed.");
		expect(tool.run({ name: "" })).toStartWith("Not done: name");
		expect(tool.run({ name: "x".repeat(41) })).toStartWith("Not done: name");
		expect(seen).toEqual(["map"]);
	});
});

describe("code", () => {
	test("show_workspace passes the files, the command and an optional check on", () => {
		const { tool, seen } = recording(showWorkspaceTool, "Shown.");
		const check = {
			files: { "test_main.py": "assert True" },
			command: ["python3", "test_main.py"],
		};

		expect(tool.run(workspace)).toBe("Shown.");
		expect(
			tool.run({
				...workspace,
				files: { "src/lib.rs": "", "Cargo.toml": "", "_data.csv": "" },
				check,
			}),
		).toBe("Shown.");
		expect(seen).toEqual([
			workspace,
			{
				...workspace,
				files: { "src/lib.rs": "", "Cargo.toml": "", "_data.csv": "" },
				check,
			},
		]);
	});

	test("file paths stay plain and relative, and file contents are text", () => {
		const { tool, seen } = recording(showWorkspaceTool);
		const files = (given: Record<string, unknown>) =>
			tool.run({ ...workspace, files: given });

		for (const path of [
			"../escape.py",
			"/etc/passwd",
			"src/../../x",
			"a//b",
			"src/",
			".hidden",
			"with space.py",
			"",
			`${"a".repeat(121)}`,
		]) {
			expect(files({ [path]: "" })).toStartWith("Not done: files");
		}
		expect(files({ "main.py": 5 })).toStartWith('Not done: files["main.py"]');
		expect(files({})).toBe(
			"Not done: files must not have fewer than 1 properties.",
		);
		expect(
			files(Object.fromEntries([..."abcdefghi"].map((n) => [`${n}.py`, ""]))),
		).toBe("Not done: files must not have more than 8 properties.");
		expect(seen).toEqual([]);
	});

	test("show_workspace refuses a check without a command and an empty command", () => {
		const { tool, seen } = recording(showWorkspaceTool);

		expect(
			tool.run({ ...workspace, check: { files: { "t.py": "" } } }),
		).toStartWith("Not done: check");
		expect(tool.run({ ...workspace, run: [] })).toStartWith("Not done: run");
		expect(tool.run({ ...workspace, run: [""] })).toStartWith(
			"Not done: run[0]",
		);
		expect(
			tool.run({ ...workspace, run: new Array(21).fill("x") }),
		).toStartWith("Not done: run");
		expect(seen).toEqual([]);
	});

	test("run_code waits for the run and answers what came out", async () => {
		const seen: unknown[] = [];
		const tool = runCodeTool((given) => {
			seen.push(given);
			return Promise.resolve("It exited 0 after 12 ms.");
		});

		expect(await tool.run(ownRun)).toBe("It exited 0 after 12 ms.");
		expect(await tool.run({ ...ownRun, seconds: 120 })).toBe(
			"It exited 0 after 12 ms.",
		);
		expect(seen).toEqual([ownRun, { ...ownRun, seconds: 120 }]);
	});

	test("run_code keeps its time limit to 1 to 120 whole seconds and its paths plain", async () => {
		const seen: unknown[] = [];
		const tool = runCodeTool((given) => {
			seen.push(given);
			return Promise.resolve("ran");
		});

		expect(await tool.run({ ...ownRun, seconds: 0 })).toStartWith(
			"Not done: seconds",
		);
		expect(await tool.run({ ...ownRun, seconds: 121 })).toStartWith(
			"Not done: seconds",
		);
		expect(await tool.run({ ...ownRun, seconds: 1.5 })).toBe(
			"Not done: seconds must be integer.",
		);
		expect(
			await tool.run({ ...ownRun, files: { "../sim.py": "" } }),
		).toStartWith("Not done: files");
		expect(seen).toEqual([]);
	});
});

describe("open sources", () => {
	const page: Page = {
		url: "https://en.wikipedia.org/wiki/Mean",
		site: "Wikipedia",
		title: "Mean",
		text: "The mean is the sum divided by the count.",
	};

	test("search_sources lists hits with their address", async () => {
		const asked: unknown[] = [];
		const sources: OpenSources = {
			...offlineSources,
			search: (where, query, language) => {
				asked.push([where, query, language]);
				return Promise.resolve([
					{ title: "Mean", url: page.url, snippet: "The average." },
					{ title: "Median", url: "https://x/m", snippet: "The middle." },
				]);
			},
		};
		const [search] = sourceTools(sources, new Map());

		expect(
			await defined(search).run({
				query: "mean",
				where: "wikipedia",
				language: "nl",
			}),
		).toBe(
			`- Mean (${page.url}): The average.\n- Median (https://x/m): The middle.`,
		);
		expect(asked).toEqual([["wikipedia", "mean", "nl"]]);
	});

	test("search_sources says when nothing turned up, or why it failed", async () => {
		const [empty] = sourceTools(
			{ ...offlineSources, search: () => Promise.resolve([]) },
			new Map(),
		);
		const [offline] = sourceTools(offlineSources, new Map());

		expect(await defined(empty).run({ query: "q", where: "arxiv" })).toBe(
			"Nothing found.",
		);
		expect(await defined(offline).run({ query: "q", where: "web" })).toBe(
			"The search did not work: offline",
		);
	});

	test("search_sources refuses an unknown place and a malformed language", async () => {
		const [search] = sourceTools(offlineSources, new Map());

		expect(
			await defined(search).run({ query: "q", where: "google" }),
		).toStartWith("Not done: where");
		expect(
			await defined(search).run({
				query: "q",
				where: "wikipedia",
				language: "EN",
			}),
		).toStartWith("Not done: language");
		expect(await defined(search).run({ query: "", where: "web" })).toStartWith(
			"Not done: query",
		);
	});

	test("read_source keeps the page under both its own and the asked address", async () => {
		const pages = new Map<string, Page>();
		const [, read] = sourceTools(
			{ ...offlineSources, read: () => Promise.resolve(page) },
			pages,
		);

		expect(
			await defined(read).run({ url: "https://en.wikipedia.org/wiki/Average" }),
		).toBe(`Mean (${page.url}):\n${page.text}`);
		expect([...pages]).toEqual([
			[page.url, page],
			["https://en.wikipedia.org/wiki/Average", page],
		]);
	});

	test("read_source that fails says why and keeps nothing", async () => {
		const pages = new Map<string, Page>();
		const [, read] = sourceTools(offlineSources, pages);

		expect(await defined(read).run({ url: page.url })).toBe(
			"Could not read it: offline",
		);
		expect(await defined(read).run({ url: "" })).toStartWith("Not done: url");
		expect(pages.size).toBe(0);
	});
});

describe("read_material", () => {
	const material = (sections: { where: string; text: string }[]) =>
		readMaterialTool({
			materialSections: async (name) =>
				name === "stats.pdf" ? { name, sections } : undefined,
		});

	test("lists the parts with the start of each, on one line", async () => {
		const tool = material([
			{ where: "Page 1", text: "Means\n\nand   medians." },
			{ where: "Page 2", text: "x".repeat(200) },
		]);

		expect(await tool.run({ from: "stats.pdf" })).toBe(
			`"stats.pdf" has these parts:\n- Page 1: Means and medians.…\n- Page 2: ${"x".repeat(160)}…`,
		);
	});

	test("reads one part, named in any case and spacing", async () => {
		const tool = material([
			{ where: "Page 1", text: "One." },
			{ where: "Page 2", text: "Two." },
		]);

		expect(await tool.run({ from: "stats.pdf", where: " page 2 " })).toBe(
			'"stats.pdf", Page 2:\nTwo.',
		);
	});

	test("a blank part lists the parts", async () => {
		const tool = material([{ where: "Page 1", text: "One." }]);

		expect(await tool.run({ from: "stats.pdf", where: "" })).toStartWith(
			'"stats.pdf" has these parts:',
		);
		expect(await tool.run({ from: "stats.pdf", where: "   " })).toStartWith(
			'"stats.pdf" has these parts:',
		);
	});

	test("cuts a long part to 24000 characters", async () => {
		const tool = material([{ where: "Page 1", text: "x".repeat(30_000) }]);

		expect(await tool.run({ from: "stats.pdf", where: "Page 1" })).toBe(
			`"stats.pdf", Page 1:\n${"x".repeat(24_000)}`,
		);
	});

	test("says when the material or the part does not exist", async () => {
		const tool = material([{ where: "Page 1", text: "One." }]);

		expect(await tool.run({ from: "notes.pdf" })).toBe(
			'There is no material called "notes.pdf".',
		);
		expect(await tool.run({ from: "stats.pdf", where: "Page 9" })).toBe(
			'"stats.pdf" has no part called "Page 9". Leave where out to list the parts.',
		);
		expect(await tool.run({ from: "" })).toStartWith("Not done: from");
	});

	test("a material with no parts lists none", async () => {
		expect(await material([]).run({ from: "stats.pdf" })).toBe(
			'"stats.pdf" has these parts:\n',
		);
	});
});

describe("quote", () => {
	const origin: SourcePart["origin"] = {
		kind: "material",
		material: materialId("L1"),
		name: "stats.pdf",
		where: "Page 3",
	};

	const quoting = (found: SourcePart["origin"] | undefined) => {
		const asked: [string, string][] = [];
		const shown: SourcePart[] = [];
		const tool = quoteTool(
			(from, quote) => {
				asked.push([from, quote]);
				return Promise.resolve(found);
			},
			(part) => shown.push(part),
		);
		return { tool, asked, shown };
	};

	test("shows a quote found word for word, trimmed, with where it is from", async () => {
		const { tool, asked, shown } = quoting(origin);

		expect(
			await tool.run({
				from: "stats.pdf",
				quote: "  The mean is the sum divided by the count. ",
				translation: " Het gemiddelde is de som gedeeld door het aantal. ",
			}),
		).toBe("Shown.");
		expect(asked).toEqual([
			["stats.pdf", "  The mean is the sum divided by the count. "],
		]);
		expect(shown).toEqual([
			{
				kind: "source",
				quote: "The mean is the sum divided by the count.",
				translation: "Het gemiddelde is de som gedeeld door het aantal.",
				origin,
			},
		]);
	});

	test("a blank translation shows no translation", async () => {
		const { tool, shown } = quoting(origin);
		const quote = { from: "stats.pdf", quote: "The mean is the sum." };

		await tool.run({ ...quote, translation: "" });
		await tool.run({ ...quote, translation: "   " });

		expect(shown).toEqual([
			{ kind: "source", quote: "The mean is the sum.", origin },
			{ kind: "source", quote: "The mean is the sum.", origin },
		]);
	});

	test("refuses a quote that is not there word for word, and shows nothing", async () => {
		const { tool, shown } = quoting(undefined);

		expect(
			await tool.run({ from: "stats.pdf", quote: "The mean is a vibe." }),
		).toBe(
			'Not shown: that text is not in "stats.pdf" word for word. Quote it exactly, or say it in your own words marked :unsourced[...].',
		);
		expect(shown).toEqual([]);
	});

	test("refuses a quote shorter than 8 characters without looking", async () => {
		const { tool, asked, shown } = quoting(origin);

		expect(await tool.run({ from: "stats.pdf", quote: "mean" })).toBe(
			"Not done: quote must not have fewer than 8 characters.",
		);
		expect(asked).toEqual([]);
		expect(shown).toEqual([]);
	});
});

describe("runToolCall", () => {
	const echo: TutorTool = {
		tool: { name: "echo", description: "", parameters: {} as never },
		run: (args) => JSON.stringify(args),
	};

	test("runs the tool the model named with its arguments", async () => {
		expect(await runToolCall([echo], call("echo", { a: 1 }))).toEqual({
			text: '{"a":1}',
			isError: false,
		});
	});

	test("an unknown tool is an error the model can read", async () => {
		expect(await runToolCall([echo], call("nope", {}))).toEqual({
			text: "There is no tool called nope.",
			isError: true,
		});
	});

	test("a tool that throws or rejects becomes an error, and the next call still runs", async () => {
		const thrower: TutorTool = {
			tool: { name: "thrower", description: "", parameters: {} as never },
			run: () => {
				throw new Error("boom");
			},
		};
		const rejecter: TutorTool = {
			tool: { name: "rejecter", description: "", parameters: {} as never },
			run: () => Promise.reject(new Error("boom")),
		};
		const tools = [thrower, rejecter, echo];

		expect(await runToolCall(tools, call("thrower", {}))).toEqual({
			text: "thrower failed. Carry on without it.",
			isError: true,
		});
		expect(await runToolCall(tools, call("rejecter", {}))).toEqual({
			text: "rejecter failed. Carry on without it.",
			isError: true,
		});
		expect(await runToolCall(tools, call("echo", {}))).toEqual({
			text: "{}",
			isError: false,
		});
	});

	test("an invalid argument is a plain answer, not an error", async () => {
		const { tool } = recording(closeVisualTool);

		expect(await runToolCall([tool], call("close_visual", {}))).toEqual({
			text: "Not done: must have required properties name.",
			isError: false,
		});
	});
});
