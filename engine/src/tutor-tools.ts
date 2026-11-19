import type { Tool, ToolCall } from "@earendil-works/pi-ai";
import type { SourcePart } from "@flawlezz/protocol";
import Type, { type Static } from "typebox";
import { Compile } from "typebox/compile";
import { MapChangeSchema } from "./library/edit.ts";
import type { MaterialLibrary } from "./library/library.ts";
import { logProblem } from "./log.ts";
import type { Page } from "./page.ts";
import type { OpenSources } from "./sources.ts";

/** Text the library keeps or the learner sees needs more than spaces; `minLength` alone lets "  " through. */
const filled = "\\S";

const NoteKnowledge = Type.Object({
	idea: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 120,
		description:
			"The idea's title on the map. A new title adds the idea to the map.",
	}),
	state: Type.Union(
		[Type.Literal("knows"), Type.Literal("partly"), Type.Literal("not-yet")],
		{ description: "Where the learner stands on it." },
	),
	evidence: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 400,
		description: "What you saw, in one sentence, so you can build on it later.",
	}),
	region: Type.Optional(
		Type.String({
			maxLength: 80,
			description:
				"Only for a new idea: the region it belongs to, such as 'Hypothesis testing'.",
		}),
	),
	island: Type.Optional(
		Type.String({
			maxLength: 80,
			description:
				"Only for a new region: the whole domain it lies in, such as 'Statistics'.",
		}),
	),
});
const checkNoteKnowledge = Compile(NoteKnowledge);

const EditMap = Type.Object({
	changes: Type.Array(MapChangeSchema, {
		minItems: 1,
		maxItems: 60,
		description: "Applied in order, all or nothing.",
	}),
});
const checkEditMap = Compile(EditMap);

const StartLesson = Type.Object({
	idea: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 120,
		description: "The title of the idea on the map that the lesson teaches.",
	}),
	title: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 80,
		description: "What the learner sees, short: 'Where sample averages land'.",
	}),
	why: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 300,
		description: "Why this idea now, in one sentence built on what they know.",
	}),
	minutes: Type.Integer({
		minimum: 5,
		maximum: 60,
		description: "About how long it takes.",
	}),
});
const checkStartLesson = Compile(StartLesson);

const FinishLesson = Type.Object({
	learned: Type.Array(
		Type.String({ minLength: 1, pattern: filled, maxLength: 120 }),
		{
			minItems: 1,
			maxItems: 12,
			description: "Titles of the ideas on the map that are now the learner's.",
		},
	),
	summary: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 300,
		description: "What they can do now, in one sentence.",
	}),
	noticed: Type.Optional(
		Type.String({
			minLength: 1,
			pattern: filled,
			maxLength: 300,
			description:
				"Only when something stood out: what about your teaching worked or did not for this learner, in one sentence. 'The picture made it click; the formula first lost them.'",
		}),
	),
});
const checkFinishLesson = Compile(FinishLesson);

const ShowVisual = Type.Object({
	name: Type.String({
		pattern: "^[a-z0-9-]{1,40}$",
		description:
			"A short name, such as dice-averages. Showing the same name again replaces it.",
	}),
	title: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 80,
		description: "What the learner sees above it.",
	}),
	code: Type.String({
		minLength: 1,
		maxLength: 30_000,
		description:
			"The scene: one Kit.scene({...}) call, as the visual kit describes.",
	}),
});
const checkShowVisual = Compile(ShowVisual);

const ShowMap = Type.Object({
	ideas: Type.Array(
		Type.String({ minLength: 1, pattern: filled, maxLength: 120 }),
		{
			minItems: 1,
			maxItems: 12,
			description: "Titles of the ideas on the map to close in on.",
		},
	),
	title: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 80,
		description: "What the learner sees above it: 'You skipped two steps'.",
	}),
});
const checkShowMap = Compile(ShowMap);

const MarkAnswer = Type.Object({
	ask: Type.String({
		minLength: 1,
		maxLength: 40,
		description: "The ask block's name, from {#name}.",
	}),
	verdict: Type.Union([Type.Literal("spot-on"), Type.Literal("close")], {
		description: "spot-on: right, for the right reasons. close: nearly there.",
	}),
});
const checkMarkAnswer = Compile(MarkAnswer);

const files = (description: string) =>
	Type.Record(Type.String(), Type.String({ maxLength: 50_000 }), {
		minProperties: 1,
		maxProperties: 8,
		// A pattern on the key schema only picks which values it checks; any other key would pass.
		propertyNames: {
			pattern: "^[A-Za-z0-9_][A-Za-z0-9_.-]*(/[A-Za-z0-9_][A-Za-z0-9_.-]*)*$",
			maxLength: 120,
		},
		description,
	});
const command = (description: string) =>
	Type.Array(Type.String({ minLength: 1, maxLength: 500 }), {
		minItems: 1,
		maxItems: 20,
		description,
	});
const ShowWorkspace = Type.Object({
	name: Type.String({
		pattern: "^[a-z0-9-]{1,40}$",
		description:
			"A short name, such as mean-of-a-list. Showing the same name again replaces it.",
	}),
	title: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 80,
		description: "What the learner sees above it.",
	}),
	language: Type.String({
		minLength: 1,
		maxLength: 40,
		description: "The language as the learner knows it: Python, Rust, SQL.",
	}),
	image: Type.String({
		minLength: 1,
		maxLength: 200,
		description:
			"A public Linux container image with the language's tools, such as python:3.13-slim, node:22-slim, gcc:14, rust:1-slim, eclipse-temurin:21, golang:1.23. Prefer slim ones: the first run downloads it.",
	}),
	files: files(
		"The files the learner edits, by path, with what they start with.",
	),
	run: command(
		'What Run does, in the files\' folder with no shell: ["python3", "main.py"], or ["sh", "-c", "gcc main.c -o main && ./main"].',
	),
	check: Type.Optional(
		Type.Object({
			files: files(
				"Your test files, shown to the learner read only, placed next to theirs.",
			),
			command: command("Runs your test; it passes when it exits 0."),
		}),
	),
});
const checkShowWorkspace = Compile(ShowWorkspace);

const ShowPad = Type.Object({
	name: Type.String({
		pattern: "^[a-z0-9-]{1,40}$",
		description:
			"A short name, such as solve-quadratic. Showing the same name again replaces it.",
	}),
	title: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 80,
		description:
			"What the learner sees above it: the task, such as Solve for x.",
	}),
	lines: Type.Array(Type.String({ maxLength: 2000 }), {
		maxItems: 20,
		description:
			"The lines the pad opens with, one formula each, in LaTeX without $ signs: the equation to solve, or the first step. Empty for a blank pad.",
	}),
});
const checkShowPad = Compile(ShowPad);

const RunCode = Type.Object({
	language: Type.String({
		minLength: 1,
		maxLength: 40,
		description: "The language as the learner knows it: Python, Julia, R.",
	}),
	image: Type.String({
		minLength: 1,
		maxLength: 200,
		description:
			"A public Linux container image with what the code needs, such as python:3.13-slim (add numpy and friends with a python image that has them, like jupyter/scipy-notebook), julia:1, r-base. The first run downloads it.",
	}),
	files: files("The files, by path."),
	command: command(
		'What to run, in the files\' folder with no shell: ["python3", "sim.py"].',
	),
	seconds: Type.Optional(
		Type.Integer({
			minimum: 1,
			maximum: 120,
			description: "Time limit; 20 seconds unless a simulation needs longer.",
		}),
	),
});
const checkRunCode = Compile(RunCode);

const CloseVisual = Type.Object({
	name: Type.String({ minLength: 1, maxLength: 40 }),
});
const checkCloseVisual = Compile(CloseVisual);

const Remember = Type.Object({
	fact: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 200,
		description:
			"One short fact about the learner, in the third person: 'Statistics exam on 5 December, written, 3 hours'.",
	}),
});
const checkRemember = Compile(Remember);

const ProposeTeaching = Type.Object({
	rule: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 200,
		description:
			"The change, as a rule for yourself: 'Show a picture before the formula.'",
	}),
	why: Type.String({
		minLength: 1,
		pattern: filled,
		maxLength: 300,
		description:
			"What you saw that led to it, in one sentence to the learner: 'In the last two lessons the picture clicked before the formula did.'",
	}),
});
const checkProposeTeaching = Compile(ProposeTeaching);
const AnswerTeaching = Type.Object({
	answer: Type.Union([Type.Literal("adopt"), Type.Literal("decline")], {
		description: "What the learner said: yes (adopt) or no (decline).",
	}),
	rule: Type.Optional(
		Type.String({
			minLength: 1,
			pattern: filled,
			maxLength: 200,
			description: "Only when they changed it: the rule in its new wording.",
		}),
	),
});
const checkAnswerTeaching = Compile(AnswerTeaching);

const SearchSources = Type.Object({
	query: Type.String({ minLength: 1, maxLength: 200 }),
	where: Type.Union(
		[Type.Literal("wikipedia"), Type.Literal("arxiv"), Type.Literal("web")],
		{
			description:
				"wikipedia for established knowledge, arxiv for research papers, web for everything else.",
		},
	),
	language: Type.Optional(
		Type.String({
			pattern: "^[a-z]{2,3}$",
			description: "Wikipedia's language, such as en or nl. Defaults to en.",
		}),
	),
});
const checkSearchSources = Compile(SearchSources);
const ReadSource = Type.Object({
	url: Type.String({
		minLength: 1,
		maxLength: 500,
		description:
			"A page address from a search: a Wikipedia article, an arXiv paper, or a web page.",
	}),
});
const checkReadSource = Compile(ReadSource);
const ReadMaterial = Type.Object({
	from: Type.String({
		minLength: 1,
		maxLength: 300,
		description: "The material's file name.",
	}),
	where: Type.Optional(
		Type.String({
			maxLength: 200,
			description: "The part to read, as listed; leave out to list the parts.",
		}),
	),
});
const checkReadMaterial = Compile(ReadMaterial);
const Quote = Type.Object({
	from: Type.String({
		minLength: 1,
		maxLength: 500,
		description: "The material's file name, or the address of a page you read.",
	}),
	quote: Type.String({
		minLength: 8,
		maxLength: 600,
		description: "Word for word, exactly as it stands there.",
	}),
	translation: Type.Optional(
		Type.String({
			maxLength: 800,
			description:
				"The quote in the learner's language, when the source's differs.",
		}),
	),
});
const checkQuote = Compile(Quote);

const index = /^\d+$/;
const identifier = /^[A-Za-z_]\w*$/;

/** An argument's place as the model wrote it, from a JSON pointer: `files["main.py"]`, `learned[1]`. */
function placeOf(pointer: string): string {
	return pointer
		.split("/")
		.slice(1)
		.map((key) => key.replaceAll("~1", "/").replaceAll("~0", "~"))
		.reduce((place, key) => {
			if (index.test(key)) {
				return `${place}[${key}]`;
			}
			if (identifier.test(key)) {
				return place ? `${place}.${key}` : key;
			}
			return `${place}[${JSON.stringify(key)}]`;
		}, "");
}

/** The first problem with the arguments, naming the argument so the model can fix it. */
function invalid(
	errors: Iterable<{ readonly instancePath: string; readonly message: string }>,
): string {
	const [first] = errors;
	if (!first) {
		return "Not done: invalid arguments.";
	}
	const place = placeOf(first.instancePath);
	return `Not done: ${place ? `${place} ` : ""}${first.message}.`;
}

/** A tool the tutor can call during its turn. Whatever happens, the model gets text back it can act on. */
export interface TutorTool {
	readonly tool: Tool;
	/** Answers the call. May throw; the caller turns that into a failed tool result. */
	run: (args: unknown) => string | Promise<string>;
}

/** Records where the learner stands on an idea; every turn has it. */
export function noteKnowledgeTool(
	library: Pick<MaterialLibrary, "noteKnowledge">,
): TutorTool {
	return {
		tool: {
			name: "note_knowledge",
			description:
				"Silently record where the learner stands on one idea, after they showed it (an answer, an explanation, a mistake). The learner never sees this.",
			parameters: NoteKnowledge,
		},
		run(args) {
			if (!checkNoteKnowledge.Check(args)) {
				return invalid(checkNoteKnowledge.Errors(args));
			}
			const { title, added } = library.noteKnowledge(args);
			return added
				? `Added "${title}" to the map and noted it.`
				: `Noted for "${title}".`;
		},
	};
}

/** Reshapes the map when the learner asks: ideas, their links, regions and islands. */
export function editMapTool(
	library: Pick<MaterialLibrary, "editMap">,
): TutorTool {
	return {
		tool: {
			name: "edit_map",
			description:
				"Change the learner's map, only when they ask for it: remove (delete for good or set aside), bring back, rename, merge or move ideas, change what builds on what, and rename, move or merge regions and islands. The changes apply all or nothing.",
			parameters: EditMap,
		},
		run(args) {
			if (!checkEditMap.Check(args)) {
				return invalid(checkEditMap.Errors(args));
			}
			const result = library.editMap(args.changes);
			return result.ok
				? "Done: the map changed."
				: `Nothing changed: ${result.problem}`;
		},
	};
}

/** Keeps a fact about the learner for every later chat. */
export function rememberTool(
	library: Pick<MaterialLibrary, "remember">,
): TutorTool {
	return {
		tool: {
			name: "remember",
			description:
				"Keep one fact about the learner for every later chat. They can see it and remove it.",
			parameters: Remember,
		},
		run(args) {
			if (!checkRemember.Check(args)) {
				return invalid(checkRemember.Errors(args));
			}
			library.remember(args.fact);
			return "Kept.";
		},
	};
}

/**
 * Proposing and settling a change to the tutor's own teaching. `propose` shows the proposal in
 * the chat; `answer` settles it, and refuses until the learner has replied to it.
 */
export function teachingTools(
	propose: (change: Static<typeof ProposeTeaching>) => string,
	answer: (answer: Static<typeof AnswerTeaching>) => string,
): readonly TutorTool[] {
	return [
		{
			tool: {
				name: "propose_teaching_change",
				description:
					"Propose one change to how you teach this learner, from what you saw across lessons. It shows as a card; it changes nothing until they say yes.",
				parameters: ProposeTeaching,
			},
			run(args) {
				return checkProposeTeaching.Check(args)
					? propose(args)
					: invalid(checkProposeTeaching.Errors(args));
			},
		},
		{
			tool: {
				name: "answer_teaching_change",
				description:
					"Settle the proposed teaching change once the learner answered it: adopt or decline.",
				parameters: AnswerTeaching,
			},
			run(args) {
				return checkAnswerTeaching.Check(args)
					? answer(args)
					: invalid(checkAnswerTeaching.Errors(args));
			},
		},
	];
}

/** Opens a lesson from the main chat. `start` does the opening and returns what to tell the model. */
export function startLessonTool(
	start: (plan: Static<typeof StartLesson>) => Promise<string>,
): TutorTool {
	return {
		tool: {
			name: "start_lesson",
			description:
				"Open a lesson on one idea, once the learner agreed. The app switches to the lesson, which is its own place with its own conversation.",
			parameters: StartLesson,
		},
		run(args) {
			return checkStartLesson.Check(args)
				? start(args)
				: invalid(checkStartLesson.Errors(args));
		},
	};
}

/** Closes the lesson it runs in. `finish` does the closing and returns what to tell the model. */
export function finishLessonTool(
	finish: (result: Static<typeof FinishLesson>) => string,
): TutorTool {
	return {
		tool: {
			name: "finish_lesson",
			description:
				"Close this lesson once the learner can use the idea. The app shows the map with what they learned lighting up.",
			parameters: FinishLesson,
		},
		run(args) {
			return checkFinishLesson.Check(args)
				? finish(args)
				: invalid(checkFinishLesson.Errors(args));
		},
	};
}

/** Shows the learner's map beside the chat, closed in on some ideas. `show` puts it on screen and returns what to tell the model. */
export function showMapTool(
	show: (map: Static<typeof ShowMap>) => string,
): TutorTool {
	return {
		tool: {
			name: "show_map",
			description:
				"Slide the learner's map in, closed in on some ideas, when it means something: they earned a skip, an idea just became theirs, or they ask where they are. Ideas they know light up. It replaces the visual beside the chat; close it with close_visual and the name map.",
			parameters: ShowMap,
		},
		run(args) {
			return checkShowMap.Check(args)
				? show(args)
				: invalid(checkShowMap.Errors(args));
		},
	};
}

/** Shows a visual beside the chat. `show` puts it on screen and returns what to tell the model. */
export function showVisualTool(
	show: (visual: Static<typeof ShowVisual>) => string,
): TutorTool {
	return {
		tool: {
			name: "show_visual",
			description:
				"Show a visual beside the chat: a picture, an animation to step through, or something to explore with controls. It stays as a card in the chat that brings it back.",
			parameters: ShowVisual,
		},
		run(args) {
			return checkShowVisual.Check(args)
				? show(args)
				: invalid(checkShowVisual.Errors(args));
		},
	};
}

/** Marks a locked answer that earned it; the app shows the verdict with juice to match. `mark` returns what to tell the model. */
export function markAnswerTool(
	mark: (answer: Static<typeof MarkAnswer>) => string,
): TutorTool {
	return {
		tool: {
			name: "mark_answer",
			description:
				"Mark a locked answer that earned it, before you reply about it: spot-on when it is right for the right reasons (it celebrates, so you can move on quickly), close when it is nearly there. A wrong answer gets no mark; talk it through instead.",
			parameters: MarkAnswer,
		},
		run(args) {
			return checkMarkAnswer.Check(args)
				? mark(args)
				: invalid(checkMarkAnswer.Errors(args));
		},
	};
}

/** Shows a workspace beside the chat, where the learner writes code and runs it. */
export function showWorkspaceTool(
	show: (workspace: Static<typeof ShowWorkspace>) => string,
): TutorTool {
	return {
		tool: {
			name: "show_workspace",
			description:
				"Show a workspace beside the chat where the learner writes and runs code, in nearly any language: you give the starting files, what Run does, and a check. You read along with every run; when they press Check, their run and your check's result come to you to reply to. Replaces the visual beside the chat.",
			parameters: ShowWorkspace,
		},
		run(args) {
			return checkShowWorkspace.Check(args)
				? show(args)
				: invalid(checkShowWorkspace.Errors(args));
		},
	};
}

/** Shows a pad beside the chat, where the learner works something out in formulas. */
export function showPadTool(
	show: (pad: Static<typeof ShowPad>) => string,
): TutorTool {
	return {
		tool: {
			name: "show_pad",
			description:
				"Show a pad beside the chat where the learner works something out, a line at a time: solving an equation, simplifying, a derivation, balancing a reaction, drawing a molecule. They type formulas, or write by hand when your model sees pictures. You give the typed lines it opens with. When they press Send, you get what changed on the pad: new typed lines in LaTeX, new handwriting as a picture; reply to their working, not just the last line, and when a step is wrong or missing, point at where to look without giving it. Replaces the visual beside the chat.",
			parameters: ShowPad,
		},
		run(args) {
			return checkShowPad.Check(args)
				? show(args)
				: invalid(checkShowPad.Errors(args));
		},
	};
}

/** Runs code for the tutor itself, in a throwaway Linux machine; `run` shows the learner a card and returns what came out. */
export function runCodeTool(
	run: (code: Static<typeof RunCode>) => Promise<string>,
): TutorTool {
	return {
		tool: {
			name: "run_code",
			description:
				"Run code yourself, in nearly any language, to work something out: a simulation, a numeric answer, a check of your own maths, data for a visual. There is no network. The learner sees a small card that opens to your code and its output, so write it to be read.",
			parameters: RunCode,
		},
		run(args) {
			return checkRunCode.Check(args)
				? run(args)
				: invalid(checkRunCode.Errors(args));
		},
	};
}

/** Takes a visual away when it is done; its card stays in the chat. */
export function closeVisualTool(close: (name: string) => string): TutorTool {
	return {
		tool: {
			name: "close_visual",
			description:
				"Take a visual away once it has done its job, so the chat has the room again.",
			parameters: CloseVisual,
		},
		run(args) {
			return checkCloseVisual.Check(args)
				? close(args.name)
				: invalid(checkCloseVisual.Errors(args));
		},
	};
}

/** Searching and reading the free open sources. The learner never sees results; quote what matters. */
export function sourceTools(
	sources: OpenSources,
	pages: Map<string, Page>,
): TutorTool[] {
	return [
		{
			tool: {
				name: "search_sources",
				description:
					"Search Wikipedia, arXiv or the whole web. Results are for you; read a page before relying on it, and quote what matters to the learner with quote.",
				parameters: SearchSources,
			},
			async run(args) {
				if (!checkSearchSources.Check(args)) {
					return invalid(checkSearchSources.Errors(args));
				}
				const hits = await sources
					.search(args.where, args.query, args.language)
					.catch((error: Error) => error);
				if (hits instanceof Error) {
					return `The search did not work: ${hits.message}`;
				}
				return hits.length === 0
					? "Nothing found."
					: hits
							.map((hit) => `- ${hit.title} (${hit.url}): ${hit.snippet}`)
							.join("\n");
			},
		},
		{
			tool: {
				name: "read_source",
				description:
					"Read a Wikipedia article, an arXiv paper's abstract, or a web page, to teach from it and quote it.",
				parameters: ReadSource,
			},
			async run(args) {
				if (!checkReadSource.Check(args)) {
					return invalid(checkReadSource.Errors(args));
				}
				const page = await sources
					.read(args.url)
					.catch((error: Error) => error);
				if (page instanceof Error) {
					return `Could not read it: ${page.message}`;
				}
				pages.set(page.url, page);
				pages.set(args.url, page);
				return `${page.title} (${page.url}):\n${page.text}`;
			},
		},
	];
}

/** Reads the learner's material: its parts, or one part's text. */
export function readMaterialTool(
	library: Pick<MaterialLibrary, "materialSections">,
): TutorTool {
	return {
		tool: {
			name: "read_material",
			description:
				"Read the learner's material word for word: list its parts, then read the one you need, to teach from it or quote it.",
			parameters: ReadMaterial,
		},
		async run(args) {
			if (!checkReadMaterial.Check(args)) {
				return invalid(checkReadMaterial.Errors(args));
			}
			const found = await library.materialSections(args.from);
			if (!found) {
				return `There is no material called "${args.from}".`;
			}
			const where = args.where?.trim();
			if (!where) {
				return `"${found.name}" has these parts:\n${found.sections.map((s) => `- ${s.where}: ${s.text.slice(0, 160).replace(/\s+/g, " ")}…`).join("\n")}`;
			}
			const section = found.sections.find(
				(s) => s.where.toLowerCase() === where.toLowerCase(),
			);
			return section
				? `"${found.name}", ${section.where}:\n${section.text.slice(0, 24_000)}`
				: `"${found.name}" has no part called "${where}". Leave where out to list the parts.`;
		},
	};
}

/** Shows a quote, after checking it word for word. `show` puts the checked quote on screen. */
export function quoteTool(
	find: (
		from: string,
		quote: string,
	) => Promise<SourcePart["origin"] | undefined>,
	show: (part: SourcePart) => void,
): TutorTool {
	return {
		tool: {
			name: "quote",
			description:
				"Show the learner a quote from their material or a page you read, with where it is from. It must be word for word: the app checks it and refuses anything else.",
			parameters: Quote,
		},
		async run(args) {
			if (!checkQuote.Check(args)) {
				return invalid(checkQuote.Errors(args));
			}
			const origin = await find(args.from, args.quote);
			if (!origin) {
				return `Not shown: that text is not in "${args.from}" word for word. Quote it exactly, or say it in your own words marked :unsourced[...].`;
			}
			const translation = args.translation?.trim();
			show({
				kind: "source",
				quote: args.quote.trim(),
				...(translation ? { translation } : {}),
				origin,
			});
			return "Shown.";
		},
	};
}

/** Runs one tool call against `tools` and returns the text for the model. */
export async function runToolCall(
	tools: readonly TutorTool[],
	call: ToolCall,
): Promise<{ readonly text: string; readonly isError: boolean }> {
	const tool = tools.find((t) => t.tool.name === call.name);
	if (!tool) {
		return { text: `There is no tool called ${call.name}.`, isError: true };
	}
	try {
		return { text: await tool.run(call.arguments), isError: false };
	} catch (error) {
		logProblem(`tool ${call.name} failed:`, error);
		return { text: `${call.name} failed. Carry on without it.`, isError: true };
	}
}
