import {
	conversationId,
	factId,
	lessonId,
	materialId,
	teachingId,
	unitId,
	type Command,
	type CommandResult,
	type KnowledgeState,
	type FactId,
	type Lesson,
	type LessonId,
	type LessonStatus,
	type Library,
	type Material,
	type MaterialId,
	type Reading,
	type TeachingChange,
	type TeachingId,
	type Unit,
	type UnitId,
} from "@flawlezz/protocol";
import type { TutorModel } from "../model.ts";
import {
	extract as defaultExtract,
	type IncomingFile,
	type Section,
} from "./extract.ts";
import { editMap, type MapChange } from "./edit.ts";
import {
	findUnit,
	mergeIdeas,
	placeIn,
	upgradeMap,
	withoutEmptyRegions,
} from "./map.ts";
import { ReadFailure, readSection } from "./reader.ts";
import type { LibraryStore, SavedLibrary } from "./store.ts";
import { pageOf, quotes } from "../sources.ts";
import { logProblem } from "../log.ts";

/**
 * The library without a material: ideas read only from it go, on the map or set aside, and
 * others lose it as a source. Ideas from the conversation stay, and so do regions with ideas left.
 */
function removeMaterial(library: Library, id: MaterialId): Library {
	const units = library.units.flatMap((unit) => {
		if (!unit.from.some((source) => source.material === id)) {
			return [unit];
		}
		const from = unit.from.filter((source) => source.material !== id);
		return from.length === 0 ? [] : [{ ...unit, from }];
	});
	const ids = new Set(units.map((unit) => unit.id));
	const unlink = (unit: Unit) =>
		unit.needs.every((need) => ids.has(need))
			? unit
			: { ...unit, needs: unit.needs.filter((need) => ids.has(need)) };
	return withoutEmptyRegions({
		...library,
		knowledge: Object.fromEntries(
			Object.entries(library.knowledge).filter(([unit]) =>
				ids.has(unit as never),
			),
		),
		materials: library.materials.filter((m) => m.id !== id),
		units: units.map(unlink),
	});
}

/** What the learner reads when a section could not be read; an unexpected failure is logged. */
function readingProblem(error: unknown, explain: Reader["explain"]): string {
	if (error instanceof ReadFailure) {
		return explain(error.message);
	}
	logProblem("reading failed:", error);
	return "Reading stopped unexpectedly. Try again.";
}

/** The model that reads, while one is connected. */
export interface Reader {
	readonly model: TutorModel;
	/** Whether the model accepts pictures. */
	readonly sees: boolean;
	/** Turns a provider's error into words for the learner. */
	readonly explain: (message: string) => string;
}

export type LibraryCommand = Extract<
	Command,
	{ type: "retry-reading" | "remove-material" }
>;
export type LibraryListener = (library: Library) => void;

export interface MaterialLibrary {
	readonly library: Library;
	/** Calls `listener` with the library now and after every change. Returns the unsubscribe function. */
	subscribe: (listener: LibraryListener) => () => void;
	/** Keeps a new file and queues it for reading. Throws a `MaterialProblem` for files it cannot read. */
	add: (file: IncomingFile) => Promise<Material>;
	execute: (command: LibraryCommand) => Promise<CommandResult>;
	/**
	 * Records where the learner stands on an idea, found by title. An idea the map does not have
	 * yet is added without a source, so the tutor can map what comes up in conversation.
	 */
	noteKnowledge: (note: KnowledgeNote) => {
		readonly title: string;
		readonly added: boolean;
	};
	/** Applies changes to the map in order, all or nothing; a change that cannot apply leaves it as it was and says why. */
	editMap: (
		changes: readonly MapChange[],
	) => { readonly ok: true } | { readonly ok: false; readonly problem: string };
	/** Starts a lesson on an idea, found by title (added unsourced when the map lacks it), with a conversation of its own. */
	startLesson: (plan: LessonPlan) => Lesson;
	setLessonStatus: (id: LessonId, status: LessonStatus) => void;
	/** Keeps a fact about the learner; the same fact again is kept once. */
	remember: (text: string) => void;
	forget: (id: FactId) => boolean;
	/** Proposes a change to the tutor's teaching. A proposal still waiting for an answer is dropped for it. */
	proposeTeaching: (change: {
		readonly rule: string;
		readonly why: string;
	}) => TeachingChange;
	/** Settles the waiting proposal `id`: adopted (in the learner's wording when they changed it) or declined. False when it is not waiting. */
	answerTeaching: (
		id: TeachingId,
		answer:
			| { readonly adopt: true; readonly rule?: string | undefined }
			| { readonly adopt: false },
	) => boolean;
	/** Takes back an adopted change. False when `id` is not adopted. */
	undoTeaching: (id: TeachingId) => boolean;
	/** The named material's parts and their text, for the tutor to read; undefined when no material has that name. */
	materialSections: (materialName: string) => Promise<
		| {
				readonly name: string;
				readonly sections: readonly {
					readonly where: string;
					readonly text: string;
				}[];
		  }
		| undefined
	>;
	/** Where in the named material `quote` appears word for word, if it does. */
	findQuote: (
		materialName: string,
		quote: string,
	) => Promise<
		| {
				readonly material: MaterialId;
				readonly name: string;
				readonly where: string;
		  }
		| undefined
	>;
	/** The material text an idea was read from, at most `budget` characters, with where each part is from. */
	sourceText: (unit: UnitId, budget: number) => Promise<string>;
	/** Call when the connected model changes: reading pauses without one and resumes with one. */
	modelChanged: () => void;
	/** Stops reading and waits for the last save, so the process can exit cleanly. */
	close: () => Promise<void>;
}

export interface KnowledgeNote {
	readonly idea: string;
	readonly state: KnowledgeState;
	readonly evidence: string;
	/** For an idea not on the map yet: the region it belongs to. */
	readonly region?: string;
	/** For an idea in a region not on the map yet: the island the region lies on. */
	readonly island?: string;
}

export interface LessonPlan {
	readonly title: string;
	readonly idea: string;
	readonly why: string;
	readonly minutes: number;
}

export interface LibraryOptions {
	readonly store: LibraryStore;
	readonly reader: () => Reader | undefined;
	readonly newId?: () => string;
	readonly extract?: typeof defaultExtract;
}

/**
 * Owns the learner's material and the map read from it. Material is read in the background,
 * one piece at a time and section by section, saving after every section, so a restart or a
 * dropped connection resumes where it stopped instead of paying to read it again.
 */
export async function openLibrary({
	store,
	reader,
	newId = () => crypto.randomUUID(),
	extract = defaultExtract,
}: LibraryOptions): Promise<MaterialLibrary> {
	const saved = await store.load();
	// A read cut off by a restart starts over at its saved section.
	let library: Library = {
		...saved.library,
		...upgradeMap(saved.library, newId),
		// Libraries saved before knowledge existed have none.
		knowledge: saved.library.knowledge ?? {},
		// A lesson's conversation does not survive a restart yet, so an open lesson becomes a stopped one to resume.
		lessons: (saved.library.lessons ?? []).map((l) =>
			l.status.kind === "open"
				? { ...l, status: { kind: "stopped", at: Date.now() } }
				: l,
		),
		facts: saved.library.facts ?? [],
		// A proposal belongs to the chat it was made in, which does not survive a restart.
		teaching: (saved.library.teaching ?? []).map((t) =>
			t.status.kind === "proposed" ? { ...t, status: { kind: "dropped" } } : t,
		),
		materials: saved.library.materials.map((m) =>
			m.reading.status === "reading"
				? { ...m, reading: { status: "waiting" } }
				: m,
		),
	};
	const next = new Map(Object.entries(saved.next) as [MaterialId, number][]);
	const listeners = new Set<LibraryListener>();
	let running:
		| {
				readonly id: MaterialId;
				readonly controller: AbortController;
				readonly done: Promise<void>;
		  }
		| undefined;
	let saving = Promise.resolve();
	let closed = false;

	const change = (update: (current: Library) => Library) => {
		library = update(library);
		for (const listener of listeners) {
			listener(library);
		}
		const snapshot: SavedLibrary = { library, next: Object.fromEntries(next) };
		saving = saving
			.then(() => store.save(snapshot))
			.catch((error) => logProblem("could not save the library:", error));
	};
	const updateMaterial = (
		id: MaterialId,
		update: (material: Material) => Material,
	) =>
		change((current) => ({
			...current,
			materials: current.materials.map((m) => (m.id === id ? update(m) : m)),
		}));
	const setReading = (id: MaterialId, reading: Reading) =>
		updateMaterial(id, (m) => ({ ...m, reading }));

	function pump(): void {
		if (running || closed) {
			return;
		}
		const material = library.materials.find(
			(m) => m.reading.status === "waiting",
		);
		const current = reader();
		if (!(material && current)) {
			return;
		}
		const controller = new AbortController();
		const done = read(material.id, current, controller.signal).finally(() => {
			running = undefined;
			pump();
		});
		running = { id: material.id, controller, done };
	}

	/** Reads `section`, number `index` of `total`, and adds what it taught; false when the reading ends here, stopped, failed or cancelled. */
	async function readStep(
		id: MaterialId,
		{ model, sees, explain }: Reader,
		{
			section,
			index,
			total,
		}: {
			readonly section: Section;
			readonly index: number;
			readonly total: number;
		},
		signal: AbortSignal,
	): Promise<boolean> {
		if (signal.aborted) {
			return false;
		}
		setReading(id, {
			status: "reading",
			at: section.where,
			done: index,
			total,
		});
		if (section.image && !sees) {
			setReading(id, {
				status: "stopped",
				problem:
					"The connected model can't see pictures. Pick one that can, then try again.",
				done: index,
				total,
			});
			return false;
		}
		try {
			const known = {
				titles: library.units.map((unit) => unit.title),
				regions: library.regions,
			};
			const { ideas, cost } = await readSection(model, section, known, signal);
			if (signal.aborted) {
				return false;
			}
			next.set(id, index + 1);
			change((current) => ({
				...current,
				materials: current.materials.map((m) =>
					m.id === id ? { ...m, cost: m.cost + cost } : m,
				),
				...mergeIdeas(
					current,
					ideas,
					{ material: id, where: section.where },
					newId,
				),
			}));
			return true;
		} catch (error) {
			if (!signal.aborted) {
				setReading(id, {
					status: "stopped",
					problem: readingProblem(error, explain),
					done: index,
					total,
				});
			}
			return false;
		}
	}

	async function read(
		id: MaterialId,
		activeReader: Reader,
		signal: AbortSignal,
	): Promise<void> {
		const sections = await store.sections(id);
		if (!sections) {
			setReading(id, {
				status: "stopped",
				problem: "The file for this material is missing. Add it again.",
				done: 0,
				total: 0,
			});
			return;
		}
		const start = next.get(id) ?? 0;
		const total = sections.length;
		for (const [index, section] of sections.entries()) {
			if (index < start) {
				continue;
			}
			// biome-ignore lint/performance/noAwaitInLoops: sections are read in order, one at a time: each is told the ideas found before it, and a stop ends the reading where it is.
			const goOn = await readStep(
				id,
				activeReader,
				{ section, index, total },
				signal,
			);
			if (!goOn) {
				return;
			}
		}
		setReading(id, { status: "read" });
	}

	/** Material by the name the tutor uses for it: the file name, or a recognisable part of it. */
	function byName(name: string): Material | undefined {
		const wanted = name.trim().toLowerCase();
		return (
			library.materials.find((m) => m.name.toLowerCase() === wanted) ??
			library.materials.find((m) => m.name.toLowerCase().includes(wanted))
		);
	}

	/**
	 * The idea with this title, on the map or set aside (where it stays), added to the map without
	 * a source when it is in neither. A new idea lands in `region`, on `island` when the region is new.
	 */
	function ensureUnit(
		title: string,
		summary: string,
		place: {
			readonly region?: string | undefined;
			readonly island?: string | undefined;
		} = {},
	): { readonly unit: Unit; readonly added: boolean } {
		const existing = findUnit(library.units, title);
		if (existing) {
			return { unit: existing, added: false };
		}
		const name = place.region?.trim() || "From our conversation";
		// A new region named without an island gets an island of its own name.
		const { regions, region } = placeIn(
			library.regions,
			{ region: name, island: place.island },
			name,
			newId,
		);
		const unit: Unit = {
			id: unitId(newId()),
			title: title.trim(),
			summary: summary.trim(),
			region: region.id,
			needs: [],
			from: [],
		};
		change((current) => ({
			...current,
			regions,
			units: [...current.units, unit],
		}));
		return { unit, added: true };
	}

	/** Stops the running read, if it is `id` or any when `id` is undefined, and waits for it to end. */
	async function stopReading(id?: MaterialId): Promise<void> {
		const current = running;
		if (!current || (id !== undefined && current.id !== id)) {
			return;
		}
		current.controller.abort();
		await current.done.catch(() => {
			// The read reports its own failure; stopping only waits for it to end.
		});
	}

	queueMicrotask(pump);

	return {
		get library() {
			return library;
		},
		subscribe(listener) {
			listener(library);
			listeners.add(listener);
			return () => listeners.delete(listener);
		},
		async add(file) {
			const extracted = await extract(file);
			const id = materialId(newId());
			await store.put(id, file, extracted.sections);
			const material: Material = {
				id,
				name: file.name,
				kind: extracted.kind,
				extent: extracted.extent,
				reading: { status: "waiting" },
				cost: 0,
			};
			change((current) => ({
				...current,
				materials: [...current.materials, material],
			}));
			pump();
			return material;
		},
		async execute(command) {
			const material = library.materials.find((m) => m.id === command.material);
			if (!material) {
				return {
					ok: false,
					error: {
						code: "unknown-material",
						message: `no material "${command.material}"`,
					},
				};
			}
			switch (command.type) {
				case "retry-reading":
					if (material.reading.status === "stopped") {
						setReading(material.id, { status: "waiting" });
					}
					pump();
					return { ok: true };
				case "remove-material":
					await stopReading(material.id);
					next.delete(material.id);
					change((current) => removeMaterial(current, material.id));
					await store
						.remove(material.id)
						.catch((error) =>
							logProblem("could not delete the material's files:", error),
						);
					return { ok: true };
			}
		},
		noteKnowledge({ idea, state, evidence, region, island }) {
			const { unit, added } = ensureUnit(idea, evidence, { region, island });
			change((current) => ({
				...current,
				knowledge: {
					...current.knowledge,
					[unit.id]: { state, evidence: evidence.trim(), at: Date.now() },
				},
			}));
			return { title: unit.title, added };
		},
		editMap(changes) {
			const result = editMap(library, changes, newId);
			if (!result.ok) {
				return result;
			}
			change(() => result.library);
			return { ok: true };
		},
		startLesson({ title, idea, why, minutes }) {
			const { unit } = ensureUnit(idea, why);
			const id = lessonId(newId());
			const lesson: Lesson = {
				id,
				conversation: conversationId(`lesson-${id}`),
				title: title.trim(),
				idea: unit.id,
				why: why.trim(),
				minutes,
				status: { kind: "open" },
				startedAt: Date.now(),
			};
			change((current) => ({
				...current,
				lessons: [...current.lessons, lesson],
			}));
			return lesson;
		},
		setLessonStatus(id, status) {
			change((current) => ({
				...current,
				lessons: current.lessons.map((l) =>
					l.id === id ? { ...l, status } : l,
				),
			}));
		},
		remember(text) {
			const fact = text.trim();
			if (
				library.facts.some((f) => f.text.toLowerCase() === fact.toLowerCase())
			) {
				return;
			}
			change((current) => ({
				...current,
				facts: [
					...current.facts,
					{ id: factId(newId()), text: fact, at: Date.now() },
				],
			}));
		},
		forget(id) {
			if (!library.facts.some((f) => f.id === id)) {
				return false;
			}
			change((current) => ({
				...current,
				facts: current.facts.filter((f) => f.id !== id),
			}));
			return true;
		},
		proposeTeaching({ rule, why }) {
			const proposal: TeachingChange = {
				id: teachingId(newId()),
				rule: rule.trim(),
				why: why.trim(),
				at: Date.now(),
				status: { kind: "proposed" },
			};
			change((current) => ({
				...current,
				teaching: [
					...current.teaching.map((t) =>
						t.status.kind === "proposed"
							? { ...t, status: { kind: "dropped" as const } }
							: t,
					),
					proposal,
				],
			}));
			return proposal;
		},
		answerTeaching(id, answer) {
			if (
				library.teaching.find((t) => t.id === id)?.status.kind !== "proposed"
			) {
				return false;
			}
			const at = Date.now();
			const settle = (t: TeachingChange): TeachingChange =>
				answer.adopt
					? {
							...t,
							rule: answer.rule?.trim() || t.rule,
							status: { kind: "adopted", at },
						}
					: { ...t, status: { kind: "declined", at } };
			change((current) => ({
				...current,
				teaching: current.teaching.map((t) => (t.id === id ? settle(t) : t)),
			}));
			return true;
		},
		undoTeaching(id) {
			if (
				library.teaching.find((t) => t.id === id)?.status.kind !== "adopted"
			) {
				return false;
			}
			change((current) => ({
				...current,
				teaching: current.teaching.map((t) =>
					t.id === id
						? { ...t, status: { kind: "undone", at: Date.now() } }
						: t,
				),
			}));
			return true;
		},
		async materialSections(materialName) {
			const material = byName(materialName);
			if (!material) {
				return;
			}
			const sections = (await store.sections(material.id)) ?? [];
			return {
				name: material.name,
				sections: sections.map((s) => ({
					where: s.where,
					text: s.text ?? "(a picture)",
				})),
			};
		},
		async findQuote(materialName, quote) {
			const material = byName(materialName);
			if (!material) {
				return;
			}
			const section = (await store.sections(material.id))?.find(
				(s) => s.text !== undefined && quotes(s.text, quote),
			);
			if (!section?.text) {
				return;
			}
			const page = pageOf(section.text, quote);
			return {
				material: material.id,
				name: material.name,
				where: page ? `Page ${page}` : section.where,
			};
		},
		async sourceText(id, budget) {
			const unit = library.units.find((u) => u.id === id);
			if (!unit) {
				return "";
			}
			const found = await Promise.all(
				unit.from.map(async (source) => ({
					source,
					sections: await store.sections(source.material),
				})),
			);
			const parts: string[] = [];
			let left = budget;
			for (const { source, sections } of found) {
				const material = library.materials.find(
					(m) => m.id === source.material,
				);
				const section = sections?.find((s) => s.where === source.where);
				if (!(material && section?.text) || left <= 0) {
					continue;
				}
				const text = section.text.slice(0, left);
				left -= text.length;
				parts.push(`From "${material.name}", ${source.where}:\n${text}`);
			}
			return parts.join("\n\n");
		},
		modelChanged() {
			if (reader()) {
				return pump();
			}
			const current = running;
			if (!current) {
				return;
			}
			stopReading()
				.then(() => setReading(current.id, { status: "waiting" }))
				.catch((error) => logProblem("could not pause the reading:", error));
		},
		async close() {
			closed = true;
			await stopReading();
			await saving;
		},
	};
}
