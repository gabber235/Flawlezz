import { afterEach, beforeEach, describe, expect, test } from "bun:test";
import { mkdtemp, readdir, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type {
	AssistantMessage,
	AssistantMessageEvent,
	Context,
} from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import { type Library, materialId } from "@flawlezz/protocol";
import type { TutorModel } from "../model.ts";
import { defined } from "../test-support.ts";
import {
	type Extracted,
	type IncomingFile,
	MaterialProblem,
	type Section,
} from "./extract.ts";
import { openLibrary, type Reader } from "./library.ts";
import { folderLibraryStore, memoryLibraryStore } from "./store.ts";

type Reply = AssistantMessage | Error | Promise<AssistantMessage>;

/** A model that answers each read from `replies`, in order, and records what it was shown. */
function scriptedModel(replies: Reply[]) {
	const seen: string[] = [];
	const model: TutorModel = async function* (
		context: Context,
		signal: AbortSignal,
	): AsyncGenerator<AssistantMessageEvent> {
		const { content } = defined(context.messages[0]);
		seen.push(
			typeof content === "string"
				? content
				: content
						.map((part) =>
							part.type === "text" ? part.text : `[${part.type}]`,
						)
						.join(" "),
		);
		const reply = replies.shift();
		if (!reply) {
			throw new Error("no reply scripted");
		}
		const message = await Promise.race([
			reply,
			new Promise<never>((_, reject) =>
				signal.addEventListener("abort", () => reject(new Error("aborted"))),
			),
		]).catch((error: Error) => error);
		if (message instanceof Error) {
			yield {
				type: "error",
				reason: signal.aborted ? "aborted" : "error",
				error: {
					...fauxAssistantMessage(""),
					stopReason: "error",
					errorMessage: message.message,
				},
			};
			return;
		}
		yield { type: "done", reason: "toolUse", message };
	};
	return { model, seen };
}

const noted = (titles: string[], cost = 0.01): AssistantMessage => {
	const message = fauxAssistantMessage(
		fauxToolCall("note_ideas", {
			ideas: titles.map((title) => ({
				title,
				summary: `About ${title}.`,
				region: "Testing",
				island: "Software",
				needs: [],
			})),
		}),
		{ stopReason: "toolUse" },
	);
	return {
		...message,
		usage: { ...message.usage, cost: { ...message.usage.cost, total: cost } },
	};
};

const uuid =
	/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const partName = /This part: ([^.]+)/;
const sections = (...wheres: string[]): Section[] =>
	wheres.map((where) => ({ where, text: `Text of ${where}.` }));
const fakeExtract =
	(byName: Record<string, Section[]>) =>
	async (incoming: IncomingFile): Promise<Extracted> => ({
		kind: "pdf",
		extent: `${defined(byName[incoming.name]).length} parts`,
		sections: defined(byName[incoming.name]),
	});
const file = (name: string): IncomingFile => ({
	name,
	mediaType: "application/pdf",
	bytes: new Uint8Array(),
});

function ids() {
	let next = 0;
	return () => `id${++next}`;
}

/** Resolves with the first library, current or later, that satisfies `matches`. */
function libraryWhere(
	library: { subscribe: (listener: (l: Library) => void) => () => void },
	matches: (l: Library) => boolean,
): Promise<Library> {
	return new Promise((resolve) => {
		let done = false;
		let stop: (() => void) | undefined;
		stop = library.subscribe((current) => {
			if (done || !matches(current)) {
				return;
			}
			done = true;
			stop?.();
			resolve(current);
		});
		if (done) {
			stop();
		}
	});
}
const statusOf = (name: string) => (l: Library) =>
	l.materials.find((m) => m.name === name)?.reading.status;

const reader = (model: TutorModel, sees = true): Reader => ({
	model,
	sees,
	explain: (message) => `Explained: ${message}`,
});

describe("material library", () => {
	test("reads material section by section, showing where it is and growing the map", async () => {
		const { model, seen } = scriptedModel([
			noted(["Unit tests"]),
			noted(["Unit tests", "Test oracles"], 0.02),
		]);
		const store = memoryLibraryStore();
		const library = await openLibrary({
			store,
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({
				"intro.pdf": sections("Pages 1 to 9", "Pages 10 to 17"),
			}),
		});
		const progress: string[] = [];
		library.subscribe((l) => {
			const reading = l.materials[0]?.reading;
			const step =
				reading?.status === "reading"
					? `${reading.at} ${reading.done}/${reading.total}`
					: undefined;
			if (step && progress.at(-1) !== step) {
				progress.push(step);
			}
		});

		const material = await library.add(file("intro.pdf"));
		expect(material as unknown).toEqual({
			id: "id1",
			name: "intro.pdf",
			kind: "pdf",
			extent: "2 parts",
			reading: { status: "waiting" },
			cost: 0,
		});
		const read = await libraryWhere(
			library,
			(l) => statusOf("intro.pdf")(l) === "read",
		);

		expect(progress).toEqual(["Pages 1 to 9 0/2", "Pages 10 to 17 1/2"]);
		expect(
			read.units.map((u) => [u.title, u.from.map((s) => s.where)]),
		).toEqual([
			["Unit tests", ["Pages 1 to 9", "Pages 10 to 17"]],
			["Test oracles", ["Pages 10 to 17"]],
		]);
		expect(defined(read.materials[0]).cost).toBeCloseTo(0.03);
		expect(seen[0]).toContain("No islands yet.");
		expect(seen[1]).toContain(
			"Islands and their regions so far:\n- Software: Testing",
		);
		expect(seen[1]).toContain("Ideas already found:\n- Unit tests");
		await library.close();
		expect(store.saved().library).toEqual(read);
	});

	test("waits for a model, then reads once one is connected", async () => {
		const { model } = scriptedModel([noted(["A"])]);
		let connected: Reader | undefined;
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => connected,
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Page 1") }),
		});
		await library.add(file("a.pdf"));
		await Bun.sleep(5);
		expect(statusOf("a.pdf")(library.library)).toBe("waiting");
		connected = reader(model);
		library.modelChanged();
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");
	});

	test("a restart resumes at the section it stopped at", async () => {
		const store = memoryLibraryStore();
		let release!: (message: AssistantMessage) => void;
		const first = scriptedModel([
			noted(["A"]),
			new Promise<AssistantMessage>((resolve) => {
				release = resolve;
			}),
		]);
		const before = await openLibrary({
			store,
			reader: () => reader(first.model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1", "Part 2") }),
		});
		await before.add(file("a.pdf"));
		await libraryWhere(
			before,
			(l) =>
				l.materials[0]?.reading.status === "reading" &&
				l.materials[0].reading.done === 1,
		);
		await before.close();
		release(noted(["Too late"]));

		const second = scriptedModel([noted(["B"])]);
		const after = await openLibrary({
			store,
			reader: () => reader(second.model),
			newId: ids(),
		});
		const read = await libraryWhere(
			after,
			(l) => statusOf("a.pdf")(l) === "read",
		);
		expect(second.seen).toHaveLength(1);
		expect(second.seen[0]).toContain("This part: Part 2.");
		expect(read.units.map((u) => u.title)).toEqual(["A", "B"]);
	});

	test("a failed read stops with words for the learner, and a retry picks up there", async () => {
		const { model, seen } = scriptedModel([
			noted(["A"]),
			new Error("402 no credit"),
			noted(["B"]),
		]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1", "Part 2") }),
		});
		const material = await library.add(file("a.pdf"));
		const stopped = await libraryWhere(
			library,
			(l) => statusOf("a.pdf")(l) === "stopped",
		);
		expect(defined(stopped.materials[0]).reading).toEqual({
			status: "stopped",
			problem: "Explained: 402 no credit",
			done: 1,
			total: 2,
		});

		expect(
			await library.execute({ type: "retry-reading", material: material.id }),
		).toEqual({ ok: true });
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");
		expect(seen.map((s) => defined(s.match(partName))[1])).toEqual([
			"Part 1",
			"Part 2",
			"Part 2",
		]);
	});

	test("a picture needs a model that can see", async () => {
		const { model } = scriptedModel([]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model, false),
			newId: ids(),
			extract: async () => ({
				kind: "image",
				extent: "a picture",
				sections: [
					{
						where: "The picture",
						image: { data: "AQID", mimeType: "image/png" },
					},
				],
			}),
		});
		await library.add(file("board.png"));
		const stopped = await libraryWhere(
			library,
			(l) => statusOf("board.png")(l) === "stopped",
		);
		expect(defined(stopped.materials[0]).reading).toMatchObject({
			problem:
				"The connected model can't see pictures. Pick one that can, then try again.",
		});
	});

	test("reads one piece at a time, in the order they came", async () => {
		const { model, seen } = scriptedModel([noted(["A"]), noted(["B"])]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({
				"a.pdf": sections("A part"),
				"b.pdf": sections("B part"),
			}),
		});
		await library.add(file("a.pdf"));
		await library.add(file("b.pdf"));
		expect(statusOf("b.pdf")(library.library)).toBe("waiting");
		await libraryWhere(library, (l) => statusOf("b.pdf")(l) === "read");
		expect(seen.map((s) => defined(s.match(partName))[1])).toEqual([
			"A part",
			"B part",
		]);
	});

	test("removing material stops its reading and takes away the ideas only it had", async () => {
		const { model } = scriptedModel([
			noted(["Shared", "Only B"]),
			noted(["Shared", "Only A"]),
			new Promise<AssistantMessage>(() => {
				// Never answers: the removal cuts this read off.
			}),
		]);
		const store = memoryLibraryStore();
		const library = await openLibrary({
			store,
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({
				"a.pdf": sections("A1", "A2"),
				"b.pdf": sections("B1"),
			}),
		});
		const b = await library.add(file("b.pdf"));
		const a = await library.add(file("a.pdf"));
		await libraryWhere(
			library,
			(l) =>
				statusOf("a.pdf")(l) === "reading" &&
				l.units.some((u) => u.title === "Only A"),
		);

		expect(
			await library.execute({ type: "remove-material", material: a.id }),
		).toEqual({ ok: true });
		expect(library.library.materials.map((m) => m.name)).toEqual(["b.pdf"]);
		expect(
			library.library.units.map((u) => [
				u.title,
				u.from.map((s) => s.material),
			]),
		).toEqual([
			["Shared", [b.id]],
			["Only B", [b.id]],
		]);
		expect(store.files.has(a.id)).toBe(false);
		expect(
			await library.execute({ type: "remove-material", material: a.id }),
		).toMatchObject({ ok: false, error: { code: "unknown-material" } });
	});

	test("knowledge is noted on the idea by title, and an idea the map lacks is added unsourced", async () => {
		const { model } = scriptedModel([noted(["Standard error"])]);
		const store = memoryLibraryStore();
		const library = await openLibrary({
			store,
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1") }),
		});
		await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");

		expect(
			library.noteKnowledge({
				idea: "standard  error",
				state: "knows",
				evidence: "Said SE halves when n quadruples.",
			}),
		).toEqual({ title: "Standard error", added: false });
		expect(
			library.noteKnowledge({
				idea: "p values",
				state: "not-yet",
				evidence: "Read p as the chance the null is true.",
				region: "Testing",
			}),
		).toEqual({ title: "p values", added: true });

		expect(
			library.noteKnowledge({
				idea: "Recursion",
				state: "partly",
				evidence: "Traced one call.",
				region: "Functions",
				island: "Programming",
			}),
		).toEqual({ title: "Recursion", added: true });
		expect(
			library.noteKnowledge({
				idea: "Small talk",
				state: "knows",
				evidence: "Chatted.",
			}),
		).toEqual({ title: "Small talk", added: true });

		const { units } = library.library;
		const place = (u: (typeof units)[number]) =>
			library.library.regions.find((r) => r.id === u.region);
		expect(
			units.map((u) => [
				u.title,
				place(u)?.name,
				place(u)?.island,
				u.from.length,
			]),
		).toEqual([
			["Standard error", "Testing", "Software", 1],
			["p values", "Testing", "Software", 0],
			["Recursion", "Functions", "Programming", 0],
			["Small talk", "From our conversation", "From our conversation", 0],
		]);
		expect(library.library.knowledge[defined(units[0]).id]).toMatchObject({
			state: "knows",
			evidence: "Said SE halves when n quadruples.",
		});
		expect(library.library.knowledge[defined(units[1]).id]).toMatchObject({
			state: "not-yet",
		});
		await library.close();
		expect(store.saved().library.knowledge).toEqual(library.library.knowledge);
	});

	test("removing material keeps the ideas that came from the conversation", async () => {
		const { model } = scriptedModel([noted(["Read idea"])]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1") }),
		});
		const a = await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");
		library.noteKnowledge({
			idea: "Said in chat",
			state: "knows",
			evidence: "Told me about it.",
		});

		await library.execute({ type: "remove-material", material: a.id });
		expect(library.library.units.map((u) => u.title)).toEqual(["Said in chat"]);
		expect(Object.keys(library.library.knowledge)).toHaveLength(1);
		expect(library.library.regions.map((r) => r.name)).toEqual([
			"From our conversation",
		]);
	});

	test("removing material also takes away set-aside ideas only it had", async () => {
		const { model } = scriptedModel([noted(["Kept aside", "Shown"])]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1") }),
		});
		const a = await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");
		expect(library.editMap([{ op: "set-aside", idea: "Kept aside" }])).toEqual({
			ok: true,
		});

		await library.execute({ type: "remove-material", material: a.id });
		expect(library.library.units).toEqual([]);
		expect(library.library.regions).toEqual([]);
	});

	test("map edits apply all or nothing and are saved", async () => {
		const { model } = scriptedModel([
			noted(["Unit tests", "Mutation testing"]),
		]);
		const store = memoryLibraryStore();
		const library = await openLibrary({
			store,
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1") }),
		});
		await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");

		expect(
			library.editMap([
				{ op: "rename", idea: "Unit tests", to: "Tests" },
				{ op: "delete", idea: "Nowhere" },
			]),
		).toEqual({
			ok: false,
			problem: expect.stringContaining('No idea called "Nowhere"'),
		});
		expect(library.library.units.map((u) => u.title)).toEqual([
			"Unit tests",
			"Mutation testing",
		]);

		expect(
			library.editMap([
				{ op: "rename", idea: "Unit tests", to: "Tests" },
				{ op: "set-aside", idea: "Mutation testing" },
			]),
		).toEqual({ ok: true });
		await library.close();
		expect(
			store.saved().library.units.map((u) => [u.title, u.aside ?? false]),
		).toEqual([
			["Tests", false],
			["Mutation testing", true],
		]);
	});

	test("a library saved before regions opens with one region per topic", async () => {
		const old = {
			library: {
				materials: [],
				units: [
					{
						id: "a",
						title: "A",
						summary: "",
						topic: "Testing",
						needs: [],
						from: [],
					},
				],
				knowledge: {},
				lessons: [],
				facts: [],
				teaching: [],
			},
			next: {},
		};
		const library = await openLibrary({
			store: memoryLibraryStore(old as never),
			reader: () => undefined,
			newId: ids(),
		});
		expect(library.library.regions).toEqual([
			{ id: "id1", name: "Testing", island: "Testing" } as never,
		]);
		expect(defined(library.library.units[0]).region).toBe(
			defined(library.library.regions[0]).id,
		);
		await library.close();
	});

	test("a lesson starts on an idea by title, with its own conversation, and survives a restart as stopped", async () => {
		const { model } = scriptedModel([noted(["Sampling distribution"])]);
		const store = memoryLibraryStore();
		const library = await openLibrary({
			store,
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({ "a.pdf": sections("Part 1") }),
		});
		await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");

		const lesson = library.startLesson({
			title: "Where averages land",
			idea: "sampling distribution",
			why: "It is what standard error measures.",
			minutes: 25,
		});
		const idea = defined(
			library.library.units.find((u) => u.title === "Sampling distribution"),
		);
		expect(lesson).toMatchObject({
			title: "Where averages land",
			idea: idea.id,
			conversation: `lesson-${lesson.id}`,
			status: { kind: "open" },
			minutes: 25,
		});
		expect(library.library.lessons).toEqual([lesson]);

		const other = library.startLesson({
			title: "New",
			idea: "Bootstrap",
			why: "Came up.",
			minutes: 10,
		});
		library.setLessonStatus(other.id, {
			kind: "finished",
			learned: [other.idea],
			summary: "Resampling.",
		});
		await library.close();

		const reopened = await openLibrary({
			store: memoryLibraryStore(store.saved()),
			reader: () => undefined,
		});
		expect(reopened.library.lessons.map((l) => l.status.kind)).toEqual([
			"stopped",
			"finished",
		]);
	});

	test("source text is the material an idea was read from, within the budget", async () => {
		const { model } = scriptedModel([noted(["A"]), noted(["B"])]);
		const library = await openLibrary({
			store: memoryLibraryStore(),
			reader: () => reader(model),
			newId: ids(),
			extract: fakeExtract({
				"a.pdf": sections("Pages 1 to 2", "Pages 3 to 4"),
			}),
		});
		await library.add(file("a.pdf"));
		await libraryWhere(library, (l) => statusOf("a.pdf")(l) === "read");
		const b = defined(library.library.units.find((u) => u.title === "B"));

		expect(await library.sourceText(b.id, 1000)).toBe(
			'From "a.pdf", Pages 3 to 4:\nText of Pages 3 to 4.',
		);
		expect(await library.sourceText(b.id, 4)).toBe(
			'From "a.pdf", Pages 3 to 4:\nText',
		);
	});

	test("one teaching change waits at a time, and one still waiting at a restart is dropped with its chat", async () => {
		const store = memoryLibraryStore();
		const before = await openLibrary({
			store,
			reader: () => undefined,
			newId: ids(),
		});
		const first = before.proposeTeaching({
			rule: "Picture first.",
			why: "Twice now.",
		});
		const second = before.proposeTeaching({
			rule: "Let them try first.",
			why: "Three times now.",
		});
		expect(before.library.teaching.map((t) => t.status.kind)).toEqual([
			"dropped",
			"proposed",
		]);
		expect(before.answerTeaching(first.id, { adopt: true })).toBe(false);
		await before.close();

		const after = await openLibrary({
			store,
			reader: () => undefined,
			newId: ids(),
		});
		expect(
			after.library.teaching.find((t) => t.id === second.id)?.status.kind,
		).toBe("dropped");
		expect(after.answerTeaching(second.id, { adopt: true })).toBe(false);
		await after.close();
	});
});

describe("material library in a folder", () => {
	let dir: string;
	beforeEach(async () => {
		dir = await mkdtemp(join(tmpdir(), "flawlezz-library-"));
	});
	afterEach(async () => {
		await rm(dir, { recursive: true, force: true });
	});

	const notes = (name: string, text: string): IncomingFile => ({
		name,
		mediaType: "",
		bytes: new TextEncoder().encode(text),
	});

	test("material read once survives a restart, with fresh random ids for everything", async () => {
		const { model } = scriptedModel([
			noted(["Kansrekening 统计", "Ελληνικά"]),
			noted(["Bayes 🙂"]),
		]);
		const library = await openLibrary({
			store: folderLibraryStore(dir),
			reader: () => reader(model),
		});
		const long = "Zin. ".repeat(3000);
		await library.add(
			notes(
				"../../Kansrekening.md",
				`# Deel één\n${long}\n# Deel twee\n${long}`,
			),
		);
		const read = await libraryWhere(
			library,
			(l) => statusOf("../../Kansrekening.md")(l) === "read",
		);
		library.noteKnowledge({
			idea: "Bayes 🙂",
			state: "partly",
			evidence: "ok",
		});
		library.remember("Exam on 3 March");
		await library.close();

		const allIds = [
			...read.materials.map((m) => m.id),
			...read.units.map((u) => u.id),
			...read.regions.map((r) => r.id),
		];
		expect(allIds).toHaveLength(5);
		expect(new Set(allIds).size).toBe(allIds.length);
		for (const id of allIds) {
			expect(id).toMatch(uuid);
		}
		expect((await readdir(join(dir, "materials"))).sort()).toEqual(
			read.materials.map((m) => m.id),
		);

		const again = await openLibrary({
			store: folderLibraryStore(dir),
			reader: () => undefined,
		});
		expect(again.library.units).toEqual(read.units);
		expect(again.library.materials).toEqual(read.materials);
		expect(again.library.facts.map((f) => f.text)).toEqual(["Exam on 3 March"]);
		expect(Object.values(again.library.knowledge)).toHaveLength(1);
		expect(
			(await again.materialSections("kansrekening"))?.sections.map(
				(s) => s.where,
			),
		).toEqual(["Deel één", "Deel twee"]);
		await again.close();
	});

	test.each(["..", "../..", "", ".", "materials", "/"])(
		"removing material by the id %p deletes nothing",
		async (id) => {
			const library = await openLibrary({
				store: folderLibraryStore(dir),
				reader: () => undefined,
				extract: fakeExtract({ "a.pdf": sections("Page 1") }),
			});
			const material = await library.add(file("a.pdf"));
			expect(
				await library.execute({
					type: "remove-material",
					material: materialId(id),
				}),
			).toEqual({
				ok: false,
				error: { code: "unknown-material", message: `no material "${id}"` },
			});
			await library.close();
			expect(await readdir(dir)).toEqual(
				expect.arrayContaining(["library.json", "materials"]),
			);
			expect(await readdir(join(dir, "materials"))).toEqual([material.id]);
		},
	);

	test("a file that cannot be read is refused and leaves nothing behind", async () => {
		const library = await openLibrary({
			store: folderLibraryStore(dir),
			reader: () => undefined,
		});
		await expect(library.add(notes("empty.md", " \n "))).rejects.toThrow(
			MaterialProblem,
		);
		await expect(library.add(notes("song.mp3", "x"))).rejects.toThrow(
			MaterialProblem,
		);
		expect(library.library.materials).toEqual([]);
		await library.close();
		expect(await readdir(dir)).toEqual([]);
	});
});
