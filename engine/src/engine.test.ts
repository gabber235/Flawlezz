import { describe, expect, test } from "bun:test";
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import {
	type ChatSummary,
	type ConversationEvent,
	conversationId,
} from "@flawlezz/protocol";
import type { CodeRunner } from "./code-runner.ts";
import { ConversationLog } from "./conversation-log.ts";
import { memoryConversationStore } from "./conversation-store.ts";
import { createEngine, type Engine } from "./engine.ts";
import {
	defined,
	memoryJournal,
	nextEvent,
	scriptedRunner,
	setupWhere,
	testAi,
	testEngine,
	testLibrary,
	testSearch,
} from "./test-support.ts";
import { tutorSystemPrompt, welcomeText } from "./tutor-voice.ts";

const main = conversationId("main");

describe("engine", () => {
	test("a say command adds the learner message and streams the tutor reply", async () => {
		const { engine } = await testEngine({
			responses: [fauxAssistantMessage("Hello there!")],
			fauxOptions: { tokenSize: { min: 1, max: 2 } },
		});
		const events: ConversationEvent[] = [];
		engine.subscribe(main, (event) => events.push(event));

		const completed = nextEvent(engine, main, "message-completed");
		expect(
			await engine.execute({ type: "say", conversationId: main, text: "hi" }),
		).toEqual({ ok: true });
		await completed;

		expect(
			engine
				.conversation(main)
				?.messages.map((m) => [m.role, m.status, m.parts]),
		).toEqual([
			["tutor", "complete", [{ kind: "text", text: welcomeText }]],
			["learner", "complete", [{ kind: "text", text: "hi" }]],
			["tutor", "complete", [{ kind: "text", text: "Hello there!" }]],
		]);
		expect(
			events.filter((e) => e.type === "text-appended").length,
		).toBeGreaterThan(1);
	});

	test("the model sees earlier finished messages as context", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage("First."),
				fauxAssistantMessage("Second."),
			],
			now: () => Date.parse("2026-11-11T12:00:00Z"),
		});

		const first = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "say", conversationId: main, text: "one" });
		await first;
		const second = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "say", conversationId: main, text: "two" });
		await second;

		expect(contexts[1]).toEqual({
			systemPrompt: `${tutorSystemPrompt}\n\nSet up: web search goes through OpenRouter.\n\nToday is Wednesday, 11 November 2026.`,
			messages: [
				{ role: "assistant", text: welcomeText },
				{ role: "user", text: "one" },
				{ role: "assistant", text: "First." },
				{ role: "user", text: "two" },
			],
		});
	});

	test("the tutor knows when the learner writes from the phone, and when they are back on the Mac", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage("Small."),
				fauxAssistantMessage("Wide."),
			],
		});

		const first = nextEvent(engine, main, "message-completed");
		await engine.execute(
			{ type: "say", conversationId: main, text: "on the bus" },
			"phone",
		);
		await first;
		const second = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "home again",
		});
		await second;

		expect(defined(contexts[0]).systemPrompt).toContain(
			"The learner is on their phone",
		);
		expect(defined(contexts[1]).systemPrompt).not.toContain("phone");
	});

	test("a failed reply is dropped with the reason, and the learner message stays", async () => {
		const { engine } = await testEngine({
			responses: [
				fauxAssistantMessage("", {
					stopReason: "error",
					errorMessage: "provider exploded",
				}),
			],
		});

		const droppedEvent = nextEvent(engine, main, "message-dropped");
		await engine.execute({ type: "say", conversationId: main, text: "hi" });
		const dropped = await droppedEvent;

		expect(dropped).toMatchObject({
			reason: "failed",
			detail: "provider exploded",
		});
		expect(engine.conversation(main)?.messages.map((m) => m.role)).toEqual([
			"tutor",
			"learner",
		]);
	});

	test("stop drops the reply that is streaming", async () => {
		const { engine } = await testEngine({
			responses: [
				fauxAssistantMessage(
					"a fairly long reply that takes its time to stream",
				),
			],
			fauxOptions: { tokensPerSecond: 4 },
		});

		const streaming = nextEvent(engine, main, "text-appended");
		const dropped = nextEvent(engine, main, "message-dropped");
		await engine.execute({ type: "say", conversationId: main, text: "hi" });
		await streaming;
		expect(
			await engine.execute({ type: "stop", conversationId: main }),
		).toEqual({ ok: true });

		expect(await dropped).toMatchObject({ reason: "stopped" });
	});

	test("a second say while the tutor is replying is refused, not interleaved", async () => {
		const { engine } = await testEngine({
			responses: [fauxAssistantMessage("slow reply here")],
			fauxOptions: { tokensPerSecond: 4 },
		});

		await engine.execute({ type: "say", conversationId: main, text: "first" });

		expect(
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "second",
			}),
		).toMatchObject({ ok: false, error: { code: "busy" } });
	});

	test("stop when nothing is streaming is a harmless no-op", async () => {
		const { engine } = await testEngine();

		expect(
			await engine.execute({ type: "stop", conversationId: main }),
		).toEqual({ ok: true });
	});

	test("commands for an unknown conversation are refused", async () => {
		const { engine } = await testEngine();

		expect(
			await engine.execute({
				type: "say",
				conversationId: conversationId("nope"),
				text: "hi",
			}),
		).toMatchObject({
			ok: false,
			error: { code: "unknown-conversation" },
		});
	});

	test("an unconnected engine refuses to talk and shows no welcome", async () => {
		const { ai } = await testAi();
		const engine = createEngine({
			ai,
			library: await testLibrary(ai),
			search: await testSearch(ai),
		});

		expect(
			await engine.execute({ type: "say", conversationId: main, text: "hi" }),
		).toMatchObject({ ok: false, error: { code: "not-connected" } });
		expect(engine.conversation(main)?.messages).toEqual([]);
	});

	test("signing in opens the empty conversation with the welcome, once", async () => {
		const { ai } = await testAi();
		const engine = createEngine({
			ai,
			library: await testLibrary(ai),
			search: await testSearch(ai),
		});
		const asked = setupWhere(ai, (setup) => setup.ai.signIn?.ask !== undefined);
		await engine.execute({
			type: "sign-in",
			provider: "openrouter",
			method: "key",
		});
		await asked;
		const welcomed = nextEvent(engine, main, "message-added");
		await engine.execute({ type: "answer-sign-in", text: "sk-or-good" });

		expect((await welcomed).message).toMatchObject({
			role: "tutor",
			status: "complete",
			parts: [{ kind: "text", text: welcomeText }],
		});
		await engine.execute({ type: "disconnect", provider: "openrouter" });
		expect(engine.conversation(main)?.messages.length).toBe(1);
	});

	test("material added in the chat shows there with a reading card, and the tutor talks while it reads", async () => {
		const { engine, contexts } = await testEngine({
			responses: [fauxAssistantMessage("What is it for?")],
			reads: [["Unit tests"]],
		});
		const replied = nextEvent(engine, main, "message-completed");
		const file = {
			name: "notes.md",
			mediaType: "text/markdown",
			bytes: new TextEncoder().encode("# Unit tests\nThey test one unit."),
		};

		const result = await engine.addMaterial(main, file);
		expect(result).toEqual({ ok: true, material: expect.any(String) });
		const { material } = result as { material: string };
		await replied;

		expect(
			engine
				.conversation(main)
				?.messages.slice(1)
				.map((m) => [m.role, m.parts]) as unknown,
		).toEqual([
			["learner", [{ kind: "material", material, name: "notes.md" }]],
			["tutor", [{ kind: "reading", material }]],
			["tutor", [{ kind: "text", text: "What is it for?" }]],
		]);
		expect(defined(contexts[0]).messages.at(-1)).toEqual({
			role: "user",
			text: '(I added "notes.md", 1 part. The app reads it in the background and shows the reading.)',
		});
		expect(defined(contexts[0]).systemPrompt).toContain(
			'- "notes.md", 1 part:',
		);
		await new Promise<void>((resolve) => {
			const stop = engine.subscribeLibrary((library) => {
				if (library.units.length === 0) {
					return;
				}
				queueMicrotask(() => stop());
				resolve();
			});
		});
		expect(engine.library.units.map((u) => u.title)).toEqual(["Unit tests"]);
	});

	test("files it cannot read are refused with words for the learner, and nothing is added", async () => {
		const { engine } = await testEngine();
		const result = await engine.addMaterial(main, {
			name: "song.mp3",
			mediaType: "audio/mpeg",
			bytes: new Uint8Array([1]),
		});
		expect(result).toMatchObject({
			ok: false,
			error: {
				code: "unreadable-material",
				message: expect.stringContaining(
					"PDFs, text and Markdown notes, and pictures work.",
				),
			},
		});
		expect(engine.conversation(main)?.messages).toHaveLength(1);
		expect(engine.library.materials).toEqual([]);
	});

	test("the tutor can call tools mid reply; their results go back and the reply carries on", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage(
					[
						fauxText("Thanks."),
						fauxToolCall("note_knowledge", {
							idea: "Standard error",
							state: "knows",
							evidence: "Knew SE halves.",
							region: "Estimation",
							island: "Statistics",
						}),
					],
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Next question."),
			],
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "It halves.",
		});
		await completed;

		expect(engine.conversation(main)?.messages.at(-1)?.parts).toEqual([
			{ kind: "text", text: "Thanks.\n\nNext question." },
		]);
		const [unit] = engine.library.units;
		expect(unit).toMatchObject({ title: "Standard error", from: [] });
		expect(engine.library.regions).toEqual([
			{ id: defined(unit).region, name: "Estimation", island: "Statistics" },
		]);
		expect(engine.library.knowledge[defined(unit).id]).toMatchObject({
			state: "knows",
			evidence: "Knew SE halves.",
		});
		expect(defined(contexts[1]).systemPrompt).toContain(
			"Island Statistics:\n Region Estimation:\n- Standard error: Knew SE halves. (not sourced) [knows: Knew SE halves.]",
		);
	});

	test("when the learner asks, the main tutor edits the map all or nothing, and still sees what it set aside", async () => {
		const setAside = { op: "set-aside", idea: "Standard error" };
		const { engine, library, contexts, toolNames } = await testEngine({
			responses: [
				fauxAssistantMessage(
					fauxToolCall("edit_map", {
						changes: [setAside, { op: "delete", idea: "Nowhere" }],
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					fauxToolCall("edit_map", {
						changes: [
							setAside,
							{ op: "rename-island", island: "Statistics", to: "Maths" },
						],
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Done, it is out of the way."),
				fauxAssistantMessage("Sure."),
			],
		});
		library.noteKnowledge({
			idea: "Standard error",
			state: "knows",
			evidence: "Knew SE halves.",
			region: "Estimation",
			island: "Statistics",
		});
		library.noteKnowledge({
			idea: "Sampling",
			state: "partly",
			evidence: "Unsure.",
			region: "Estimation",
		});

		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Take standard error off my map.",
		});
		await completed;

		expect(toolNames[0]).toContain("edit_map");
		const results = contexts.flatMap((c) =>
			c.messages.filter((m) => m.role === "toolResult").map((m) => m.text),
		);
		expect(results[0]).toContain('Nothing changed: No idea called "Nowhere"');
		expect(results.at(-1)).toBe("Done: the map changed.");
		expect(
			engine.library.units.map((u) => [u.title, u.aside ?? false]),
		).toEqual([
			["Standard error", true],
			["Sampling", false],
		]);
		expect(engine.library.regions.map((r) => r.island)).toEqual(["Maths"]);

		completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Thanks.",
		});
		await completed;
		const prompt = defined(defined(contexts.at(-1)).systemPrompt);
		expect(prompt).toContain("Island Maths:\n Region Estimation:\n- Sampling:");
		expect(prompt).toContain(
			"Set aside by the learner (off the map; bring one back only when they ask): Standard error",
		);
		expect(prompt).not.toContain("- Standard error:");
	});

	test("answers to ask blocks are locked: once, only for asked questions, and the tutor hears them", async () => {
		const ask =
			":::ask[1 of 2]{#q1 answer=number}\nBy what factor does the SE shrink when n quadruples?\n:::";
		const { engine, contexts } = await testEngine({
			responses: [fauxAssistantMessage(ask), fauxAssistantMessage("Noted.")],
		});
		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Quiz me.",
		});
		await completed;

		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q9",
				text: "2",
			}),
		).toMatchObject({ ok: false, error: { code: "unknown-ask" } });
		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q1",
				text: "  ",
			}),
		).toMatchObject({ ok: false, error: { code: "invalid-command" } });
		completed = nextEvent(engine, main, "message-completed");
		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q1",
				text: " 2 ",
			}),
		).toEqual({ ok: true });
		await completed;
		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q1",
				text: "4",
			}),
		).toMatchObject({ ok: false, error: { code: "already-answered" } });

		expect(engine.conversation(main)?.messages.at(-2)?.parts).toEqual([
			{ kind: "answer", ask: "q1", text: "2" },
		]);
		expect(defined(contexts[1]).messages.at(-1)).toEqual({
			role: "user",
			text: "(My locked answer to q1: 2)",
		});
	});

	test("the tutor can mark a locked answer spot on or close, once, and only after it was answered", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage(
					// biome-ignore lint/security/noSecrets: tutor markup, not a secret.
					":::ask{#q1 answer=number}\nBy what factor?\n:::\n:::ask{#q2}\nWhy?\n:::",
				),
				fauxAssistantMessage(
					fauxToolCall("mark_answer", { ask: "q2", verdict: "close" }),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					fauxToolCall("mark_answer", { ask: "q1", verdict: "close" }),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Exactly."),
			],
		});
		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Quiz me.",
		});
		await completed;
		completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "answer",
			conversationId: main,
			ask: "q1",
			text: "2",
		});
		await completed;

		const verdicts = defined(engine.conversation(main))
			.messages.flatMap((m) => m.parts)
			.filter((p) => p.kind === "verdict");
		expect(verdicts).toEqual([
			{ kind: "verdict", ask: "q1", verdict: "spot-on" },
		]);
		const results = defined(contexts.at(-1))
			.messages.filter((m) => m.role === "toolResult")
			.map((m) => m.text);
		expect(results).toEqual([
			"q2 is not answered yet; mark an answer after the learner locked it in.",
			"Marked spot on.",
			"q1 is already marked.",
		]);
	});

	test("I don't know is always an answer", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				// biome-ignore lint/security/noSecrets: tutor markup, not a secret.
				fauxAssistantMessage(":::ask{#why}\nWhy?\n:::"),
				fauxAssistantMessage("Fine."),
			],
		});
		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "say", conversationId: main, text: "Go." });
		await completed;
		completed = nextEvent(engine, main, "message-completed");
		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "why",
				text: "",
				dontKnow: true,
			}),
		).toEqual({ ok: true });
		await completed;
		expect(engine.conversation(main)?.messages.at(-2)?.parts).toEqual([
			{ kind: "answer", ask: "why", text: "", dontKnow: true },
		]);
		expect(defined(contexts[1]).messages.at(-1)).toEqual({
			role: "user",
			text: "(My locked answer to why: I don't know.)",
		});
	});

	test("a visual shown mid reply sits between the words before and after it, and can be closed", async () => {
		const code = "Kit.scene({ title: 'Dice', size: [400, 200], draw(d) {} })";
		const { engine } = await testEngine({
			responses: [
				fauxAssistantMessage(
					[
						fauxText("Look at this."),
						fauxToolCall("show_visual", {
							name: "dice",
							title: "Averages of dice",
							code,
						}),
					],
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					[
						fauxText("Step through it."),
						fauxToolCall("close_visual", { name: "nope" }),
					],
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(fauxToolCall("close_visual", { name: "dice" }), {
					stopReason: "toolUse",
				}),
				fauxAssistantMessage(""),
			],
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Show me.",
		});
		await completed;
		await until(
			() =>
				!defined(engine.conversation(main)).messages.some(
					(m) => m.status === "streaming",
				),
		);
		expect(
			defined(engine.conversation(main))
				.messages.slice(2)
				.map((m) => m.parts),
		).toEqual([
			[{ kind: "text", text: "Look at this." }],
			[{ kind: "visual", name: "dice", title: "Averages of dice", code }],
			[{ kind: "text", text: "Step through it." }],
			[{ kind: "visual-closed", name: "dice" }],
		]);
	});

	test("quotes are shown only when they stand word for word in the material or a page read", async () => {
		const page = {
			url: "https://en.wikipedia.org/wiki/Standard_error",
			site: "en.wikipedia.org",
			title: "Standard error",
			text: "The standard error is the standard deviation of its sampling distribution.",
		};
		const sources = { search: async () => [], read: async () => page };
		const { engine, library, contexts } = await testEngine({
			sources,
			reads: [["Standard error"]],
			responses: [
				fauxAssistantMessage(
					[
						fauxToolCall("read_material", { from: "notes" }),
						fauxToolCall("quote", {
							from: "notes.md",
							quote: "SE shrinks with the square root of n",
						}),
						fauxToolCall("quote", {
							from: "notes",
							quote: "made up words that are not there",
						}),
						fauxToolCall("read_source", { url: page.url }),
					],
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					fauxToolCall("quote", {
						from: page.url,
						quote: "the standard deviation of its sampling distribution",
						translation: "de standaardafwijking",
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(""),
			],
		});
		await engine.addMaterial(main, {
			name: "notes.md",
			mediaType: "text/markdown",
			bytes: new TextEncoder().encode(
				"# Week 3\n\nSE shrinks with the square root of n, so four times the data halves it.",
			),
		});
		await until(
			() =>
				library.library.materials[0]?.reading.status === "read" &&
				!defined(engine.conversation(main)).messages.some(
					(m) => m.status === "streaming",
				),
		);
		const material = defined(library.library.materials[0]);

		const listing = contexts.findLast((c) =>
			c.messages.some((m) => m.text.startsWith('"notes.md" has these parts')),
		);
		expect(listing).toBeDefined();
		const sourcesShown = defined(engine.conversation(main)).messages.flatMap(
			(m) => m.parts.filter((p) => p.kind === "source"),
		);
		expect(sourcesShown).toEqual([
			{
				kind: "source",
				quote: "SE shrinks with the square root of n",
				origin: {
					kind: "material",
					material: material.id,
					name: "notes.md",
					where: expect.any(String),
				},
			},
			{
				kind: "source",
				quote: "the standard deviation of its sampling distribution",
				translation: "de standaardafwijking",
				origin: {
					kind: "web",
					url: page.url,
					site: "en.wikipedia.org",
					title: "Standard error",
				},
			},
		]);
	});

	describe("lessons", () => {
		const startLesson = fauxAssistantMessage(
			fauxToolCall("start_lesson", {
				idea: "sampling distribution",
				title: "Where averages land",
				why: "You know the SE; this is what it is the spread of.",
				minutes: 20,
			}),
			{ stopReason: "toolUse" },
		);

		/** An engine whose map has the idea and whose main tutor has just opened a lesson on it. */
		async function withOpenLesson(
			options: {
				responses?: ReturnType<typeof fauxAssistantMessage>[];
				lessonResponses?: ReturnType<typeof fauxAssistantMessage>[];
			} = {},
		) {
			const opened = await testEngine({
				responses: [
					startLesson,
					fauxAssistantMessage(""),
					...(options.responses ?? []),
				],
				lessonResponses: [
					fauxAssistantMessage("Why this one, now."),
					...(options.lessonResponses ?? []),
				],
			});
			opened.library.noteKnowledge({
				idea: "Sampling distribution",
				state: "not-yet",
				evidence: "Unsure where averages cluster.",
				region: "Estimation",
			});
			const card = until(
				() =>
					opened.engine.conversation(main)?.messages.at(-1)?.parts[0]?.kind ===
					"lesson",
			);
			await opened.engine.execute({
				type: "say",
				conversationId: main,
				text: "Start lesson",
			});
			await card;
			const lesson = defined(opened.engine.library.lessons[0]);
			await until(
				() =>
					opened.engine.conversation(lesson.conversation)?.messages.at(-1)
						?.status === "complete",
			);
			return { ...opened, lesson };
		}

		test("start_lesson opens a lesson with its own conversation, briefed from the gap, and its card shows below the reply", async () => {
			const { engine, lesson, contexts, toolNames } = await withOpenLesson();
			expect(lesson).toMatchObject({
				title: "Where averages land",
				minutes: 20,
				status: { kind: "open" },
				idea: defined(engine.library.units[0]).id,
			});
			// Reshaping the map is for the main chat, where the learner asks for it.
			expect(
				toolNames[
					contexts.findIndex((c) =>
						c.systemPrompt?.includes("You are in a lesson now"),
					)
				],
			).not.toContain("edit_map");
			expect(engine.conversation(main)?.messages.at(-1)?.parts).toEqual([
				{ kind: "lesson", lesson: lesson.id },
			]);
			expect(
				engine.conversation(lesson.conversation)?.messages.map((m) => m.parts),
			).toEqual([[{ kind: "text", text: "Why this one, now." }]]);
			const briefing = defined(
				contexts.find((c) =>
					c.systemPrompt?.includes("You are in a lesson now"),
				),
			);
			expect(briefing.systemPrompt).toContain(
				'This lesson: "Where averages land", about 20 minutes.',
			);
			expect(briefing.systemPrompt).toContain("There is no material on it");
			expect(briefing.messages).toEqual([
				{ role: "user", text: "(I opened the lesson.)" },
			]);
		});

		test("finishing lights up the ideas it taught and the main chat picks up", async () => {
			const finish = fauxAssistantMessage(
				fauxToolCall("finish_lesson", {
					learned: ["Sampling distribution", "Not on the map"],
					summary: "You can say where sample averages land.",
				}),
				{ stopReason: "toolUse" },
			);
			const { engine, lesson, contexts } = await withOpenLesson({
				lessonResponses: [finish, fauxAssistantMessage("")],
				responses: [fauxAssistantMessage("Up next: the CLT.")],
			});
			const picked = until(
				() =>
					engine.conversation(main)?.messages.at(-1)?.parts[0]?.kind ===
						"text" &&
					engine.conversation(main)?.messages.at(-1)?.status === "complete",
			);
			await engine.execute({
				type: "say",
				conversationId: lesson.conversation,
				text: "They cluster at the true mean.",
			});
			await picked;

			expect(defined(engine.library.lessons[0]).status).toEqual({
				kind: "finished",
				learned: [lesson.idea],
				summary: "You can say where sample averages land.",
			});
			expect(engine.library.knowledge[lesson.idea]).toMatchObject({
				state: "knows",
				evidence:
					'Learned in the lesson "Where averages land": You can say where sample averages land.',
			});
			const mainContext = defined(
				contexts.findLast(
					(c) => !c.systemPrompt?.includes("You are in a lesson now"),
				),
			);
			expect(defined(mainContext.messages.at(-1)).text).toBe(
				'(I finished the lesson "Where averages land". What I can do now: You can say where sample averages land. The app is showing me the map.)',
			);
		});

		test("a lesson stops halfway and resumes where it was", async () => {
			const { engine, lesson, contexts } = await withOpenLesson({
				responses: [fauxAssistantMessage("Welcome back to the chat.")],
				lessonResponses: [fauxAssistantMessage("Where were we.")],
			});
			expect(
				await engine.execute({ type: "resume-lesson", lesson: lesson.id }),
			).toMatchObject({ ok: false, error: { code: "lesson-not-stopped" } });
			expect(
				await engine.execute({ type: "stop-lesson", lesson: lesson.id }),
			).toEqual({ ok: true });
			expect(defined(engine.library.lessons[0]).status).toMatchObject({
				kind: "stopped",
			});
			expect(
				await engine.execute({ type: "stop-lesson", lesson: lesson.id }),
			).toMatchObject({ ok: false, error: { code: "lesson-not-open" } });
			await until(
				() =>
					engine.conversation(main)?.messages.at(-1)?.status === "complete" &&
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);

			expect(
				await engine.execute({ type: "resume-lesson", lesson: lesson.id }),
			).toEqual({ ok: true });
			await until(
				() =>
					engine.conversation(lesson.conversation)?.messages.length === 2 &&
					defined(defined(engine.conversation(lesson.conversation)).messages[1])
						.status === "complete",
			);
			expect(defined(engine.library.lessons[0]).status).toEqual({
				kind: "open",
			});
			expect(defined(contexts.at(-1)).messages.map((m) => m.text)).toEqual([
				"(I opened the lesson.)",
				"Why this one, now.",
				"(I came back to the lesson, a few minutes after stopping.)",
			]);
			expect(
				await engine.execute({ type: "stop-lesson", lesson: "nope" as never }),
			).toMatchObject({ ok: false, error: { code: "unknown-lesson" } });
		});
	});
});

test("the setup says how the tutor searches the web, and search commands change it", async () => {
	const { engine } = await testEngine();
	const seen: string[] = [];
	const stop = engine.subscribeSetup((setup) =>
		seen.push(
			`${setup.ai.connected.length} ${setup.search.chosen} ${setup.search.using}`,
		),
	);
	// OpenRouter is connected, so its search is ready without another key.
	expect(engine.setup.search.using).toBe("openrouter");
	expect(
		await engine.execute({ type: "choose-search", engine: "duckduckgo" }),
	).toEqual({ ok: true });
	expect(
		await engine.execute({ type: "choose-search", engine: "brave" }),
	).toMatchObject({ ok: false, error: { code: "search-not-ready" } });
	stop();
	expect(seen).toEqual(["1 auto openrouter", "1 duckduckgo duckduckgo"]);
});

describe("coming back", () => {
	test("conversations are saved; a new opening starts a fresh chat that welcomes back from where the last one ended", async () => {
		const conversations = memoryConversationStore();
		const first = await testAi({
			connected: true,
			responses: [
				fauxAssistantMessage("Exam noted."),
				fauxAssistantMessage("# Welcome back!"),
			],
		});
		const library = await testLibrary(first.ai);
		library.noteKnowledge({
			idea: "Standard error",
			state: "knows",
			evidence: "Knew it.",
		});
		let clock = Date.parse("2026-11-11T10:00:00Z");
		const engine = createEngine({
			ai: first.ai,
			library,
			search: await testSearch(first.ai),
			conversations,
			now: () => clock,
			newId: (() => {
				let n = 0;
				return () => `a${++n}`;
			})(),
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "My exam is on 5 December.",
		});
		await completed;
		await until(() =>
			[...conversations.saved.values()].some((s) =>
				s.conversation.messages.some((m) =>
					m.parts.some((p) => p.kind === "text" && p.text === "Exam noted."),
				),
			),
		);

		clock = Date.parse("2026-11-13T09:00:00Z");
		const again = createEngine({
			ai: first.ai,
			library,
			search: await testSearch(first.ai),
			conversations,
			now: () => clock,
			newId: (() => {
				let n = 0;
				return () => `b${++n}`;
			})(),
		});
		await until(
			() => again.conversation(main)?.messages.at(-1)?.status === "complete",
		);
		expect(
			defined(again.conversation(main)).messages.map((m) => m.parts),
		).toEqual([[{ kind: "text", text: "# Welcome back!" }]]);
		const note = defined(defined(first.contexts.at(-1)).messages[0]).text;
		expect(note).toStartWith(
			"(I opened the app again. We last talked 2 days ago. The end of our last chat:",
		);
		expect(note).toContain("Me: My exam is on 5 December.\nYou: Exam noted.");
		expect(defined(first.contexts.at(-1)).systemPrompt).toContain(
			"Today is Friday, 13 November 2026.",
		);
		// The earlier chat is there to look back at, read only; today's is not in the list.
		const chats = await new Promise<readonly ChatSummary[]>((resolve) =>
			again.subscribeChats(resolve),
		);
		expect(chats).toEqual([
			{
				conversation: expect.any(String),
				startedAt: Date.parse("2026-11-11T10:00:00Z"),
				preview: "My exam is on 5 December.",
				turns: 1,
			},
		]);
		const past = await again.pastChat(defined(chats[0]).conversation);
		expect(defined(past).messages.map((m) => m.parts)).toContainEqual([
			{ kind: "text", text: "Exam noted." },
		]);
		expect(await again.pastChat(main)).toBeUndefined();
	});

	test("a stopped lesson resumes after a restart from what was saved", async () => {
		const conversations = memoryConversationStore();
		const startLesson = fauxAssistantMessage(
			fauxToolCall("start_lesson", {
				idea: "Sampling distribution",
				title: "Averages",
				why: "Next step.",
				minutes: 15,
			}),
			{ stopReason: "toolUse" },
		);
		const test1 = await testAi({
			connected: true,
			responses: [
				startLesson,
				fauxAssistantMessage(""),
				fauxAssistantMessage("Ok."),
				fauxAssistantMessage("Welcome back."),
			],
			lessonResponses: [
				fauxAssistantMessage("Lesson starts."),
				fauxAssistantMessage("Picking up."),
			],
		});
		const library = await testLibrary(test1.ai);
		library.noteKnowledge({
			idea: "Sampling distribution",
			state: "not-yet",
			evidence: "Unsure.",
		});
		const engine = createEngine({
			ai: test1.ai,
			library,
			search: await testSearch(test1.ai),
			conversations,
		});
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Start lesson",
		});
		await until(
			() =>
				engine.library.lessons[0] !== undefined &&
				engine
					.conversation(engine.library.lessons[0].conversation)
					?.messages.at(-1)?.status === "complete",
		);
		const lesson = defined(engine.library.lessons[0]);
		await engine.execute({ type: "stop-lesson", lesson: lesson.id });
		await until(
			() =>
				conversations.saved.get(lesson.conversation)?.conversation.messages
					.length === 1,
		);

		const again = createEngine({
			ai: test1.ai,
			library,
			search: await testSearch(test1.ai),
			conversations,
		});
		expect(
			await again.execute({ type: "resume-lesson", lesson: lesson.id }),
		).toEqual({ ok: true });
		await until(
			() =>
				again.conversation(lesson.conversation)?.messages.length === 2 &&
				defined(defined(again.conversation(lesson.conversation)).messages[1])
					.status === "complete",
		);
		expect(
			defined(again.conversation(lesson.conversation)).messages.map(
				(m) => m.parts,
			),
		).toEqual([
			[{ kind: "text", text: "Lesson starts." }],
			[{ kind: "text", text: "Picking up." }],
		]);
		const resumed = defined(
			test1.contexts.findLast((c) =>
				c.systemPrompt?.includes("You are in a lesson now"),
			),
		);
		expect(resumed.messages.map((m) => m.text)).toEqual([
			"(I opened the lesson.)",
			"Lesson starts.",
			"(I came back to the lesson, a few minutes after stopping.)",
		]);
	});

	test("the tutor keeps facts the learner can see and remove", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage(
					fauxToolCall("remember", { fact: "Exam on 5 December, written." }),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Got it."),
				fauxAssistantMessage("Ok."),
			],
		});
		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Exam on 5 December.",
		});
		await completed;
		const [fact] = engine.library.facts;
		expect(fact).toMatchObject({ text: "Exam on 5 December, written." });
		completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Thanks.",
		});
		await completed;
		expect(defined(contexts.at(-1)).systemPrompt).toContain(
			"What you remember about the learner:\n- Exam on 5 December, written.",
		);
		expect(
			await engine.execute({ type: "forget-fact", fact: defined(fact).id }),
		).toEqual({ ok: true });
		expect(engine.library.facts).toEqual([]);
		expect(
			await engine.execute({ type: "forget-fact", fact: defined(fact).id }),
		).toMatchObject({ ok: false, error: { code: "unknown-fact" } });
	});

	test("the tutor slides the map in on ideas it names, and says which are not on the map", async () => {
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage(
					fauxToolCall("note_knowledge", {
						idea: "Standard error",
						state: "knows",
						evidence: "Explained it unprompted.",
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage(
					fauxToolCall("show_map", {
						ideas: ["Standard error", "Bootstrap"],
						title: "You skipped a step",
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("On we go."),
			],
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "SE is sigma over root n.",
		});
		await completed;
		const unit = defined(
			engine.library.units.find((u) => u.title === "Standard error"),
		);
		const map = defined(engine.conversation(main))
			.messages.flatMap((m) => m.parts)
			.find((p) => p.kind === "visual");
		expect(map).toEqual({
			kind: "visual",
			name: "map",
			title: "You skipped a step",
			map: { focus: [unit.id] },
		});
		expect(
			defined(contexts.at(-1)).messages.some(
				(m) =>
					m.role === "toolResult" &&
					m.text.includes("Not on the map, so not shown: Bootstrap"),
			),
		).toBe(true);
	});

	test("a change to the tutor's teaching counts only once the learner answered it, in their words, and they can take it back", async () => {
		const propose = fauxToolCall("propose_teaching_change", {
			rule: "Show a picture before the formula.",
			why: "In the last two lessons the picture clicked before the formula did.",
		});
		const { engine, contexts } = await testEngine({
			responses: [
				fauxAssistantMessage(propose, { stopReason: "toolUse" }),
				// Settling it in the same turn, before the learner said anything, is refused.
				fauxAssistantMessage(
					fauxToolCall("answer_teaching_change", { answer: "adopt" }),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Should I teach you like that?"),
				fauxAssistantMessage(
					fauxToolCall("answer_teaching_change", {
						answer: "adopt",
						rule: "Show a picture before the formula, for new ideas.",
					}),
					{ stopReason: "toolUse" },
				),
				fauxAssistantMessage("Done."),
				fauxAssistantMessage("Ok."),
			],
		});
		let completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "How could you teach me better?",
		});
		await completed;
		const [change] = engine.library.teaching;
		expect(change).toMatchObject({
			rule: "Show a picture before the formula.",
			status: { kind: "proposed" },
		});
		expect(
			defined(engine.conversation(main)).messages.some((m) =>
				m.parts.some(
					(p) => p.kind === "teaching" && p.change === defined(change).id,
				),
			),
		).toBe(true);
		expect(
			defined(contexts.at(-1)).messages.some(
				(m) => m.role === "toolResult" && m.text.startsWith("Not settled"),
			),
		).toBe(true);

		completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Yes, but only for new ideas.",
		});
		await completed;
		expect(engine.library.teaching[0]).toMatchObject({
			rule: "Show a picture before the formula, for new ideas.",
			status: { kind: "adopted" },
		});

		completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Thanks.",
		});
		await completed;
		expect(defined(contexts.at(-1)).systemPrompt).toContain(
			"How you teach this learner (changes they agreed to; follow them in every chat and lesson):\n- Show a picture before the formula, for new ideas.",
		);

		expect(
			await engine.execute({
				type: "undo-teaching",
				change: defined(change).id,
			}),
		).toEqual({ ok: true });
		expect(defined(engine.library.teaching[0]).status.kind).toBe("undone");
		expect(
			await engine.execute({
				type: "undo-teaching",
				change: defined(change).id,
			}),
		).toMatchObject({ ok: false, error: { code: "unknown-teaching" } });
	});
});

describe("voice", () => {
	const sumsReply = (sums: { id: string; expr: string; label: string }[]) =>
		fauxAssistantMessage(fauxToolCall("show_sums", { sums }), {
			stopReason: "toolUse",
		});

	test("hear shows what is heard, with the plain arithmetic in it worked out at once", async () => {
		const { engine } = await testEngine();
		const heard = nextEvent(engine, main, "listening");

		expect(
			await engine.execute({
				type: "hear",
				conversationId: main,
				words: "twenty seven times three",
			}),
		).toEqual({ ok: true });

		expect(await heard).toEqual({
			type: "listening",
			listening: {
				words: "twenty seven times three",
				sums: [{ id: "s1", expression: "27 × 3", value: "81" }],
			},
		});
		expect(engine.conversation(main)?.listening?.words).toBe(
			"twenty seven times three",
		);
	});

	test("the sums model turns words into sums and keeps a corrected sum's id", async () => {
		const { engine, sumsPrompts } = await testEngine({
			sums: [
				sumsReply([{ id: "s1", expr: "12 * 9", label: "crates" }]),
				sumsReply([{ id: "s1", expr: "11 * 9", label: "crates" }]),
			],
		});

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twelve crates of nine bottles",
		});
		await until(() => engine.conversation(main)?.listening?.sums.length === 1);
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twelve crates of nine bottles, no, eleven crates",
		});
		await until(
			() => engine.conversation(main)?.listening?.sums[0]?.value === "99",
		);

		expect(engine.conversation(main)?.listening?.sums).toEqual([
			{ id: "s1", expression: "11 × 9", value: "99", label: "crates" },
		]);
		expect(sumsPrompts[1]).toContain("s1: crates = 12 * 9");
	});

	test("stop-hearing with send makes the learner message with its sums and the tutor replies, knowing the sums", async () => {
		const { engine, contexts } = await testEngine({
			responses: [fauxAssistantMessage("Right, 81 bottles.")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twenty seven times three",
		});
		const replied = nextEvent(engine, main, "message-completed");

		expect(
			await engine.execute({
				type: "stop-hearing",
				conversationId: main,
				send: true,
			}),
		).toEqual({ ok: true });
		await replied;

		const conversation = defined(engine.conversation(main));
		expect(conversation.listening).toBeUndefined();
		expect(
			conversation.messages.slice(1).map((m) => [m.role, m.parts]),
		).toEqual([
			[
				"learner",
				[
					{ kind: "text", text: "twenty seven times three" },
					{
						kind: "sums",
						sums: [{ id: "s1", expression: "27 × 3", value: "81" }],
					},
				],
			],
			["tutor", [{ kind: "text", text: "Right, 81 bottles." }]],
		]);
		expect(defined(contexts[0]).messages.at(-1)).toEqual({
			role: "user",
			text: "(Spoken; as the app heard it:) twenty seven times three\n(The app worked out and showed: 27 × 3 = 81)",
		});
		expect(defined(contexts[0]).systemPrompt).toContain(
			"The learner may speak instead of type.",
		);
	});

	test("stop-hearing without send drops the words", async () => {
		const { engine } = await testEngine();
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "um, never mind",
		});
		const stopped = nextEvent(engine, main, "listening");

		expect(
			await engine.execute({
				type: "stop-hearing",
				conversationId: main,
				send: false,
			}),
		).toEqual({ ok: true });

		expect(await stopped).toEqual({ type: "listening" });
		expect(engine.conversation(main)?.listening).toBeUndefined();
		expect(engine.conversation(main)?.messages.map((m) => m.role)).toEqual([
			"tutor",
		]);
	});

	test("while the tutor replies the learner can talk, and stopping queues the words to send once the reply ends", async () => {
		const { engine } = await testEngine({
			responses: [
				fauxAssistantMessage("a fairly long reply that takes its time"),
				fauxAssistantMessage("Four."),
			],
			fauxOptions: { tokensPerSecond: 4 },
		});
		await engine.execute({ type: "say", conversationId: main, text: "hi" });

		expect(
			await engine.execute({
				type: "hear",
				conversationId: main,
				words: "two plus two",
			}),
		).toEqual({ ok: true });
		expect(
			await engine.execute({
				type: "stop-hearing",
				conversationId: main,
				send: true,
			}),
		).toEqual({ ok: true });
		expect(engine.conversation(main)?.listening).toBeUndefined();
		expect(engine.conversation(main)?.queued).toEqual({
			words: "two plus two",
			sums: [{ id: "s1", expression: "2 + 2", value: "4" }],
		});
		expect(
			await engine.execute({ type: "send-queued", conversationId: main }),
		).toMatchObject({ ok: false, error: { code: "busy" } });
		await engine.execute({ type: "stop", conversationId: main });
		await until(
			() => engine.conversation(main)?.messages.at(-1)?.status !== "streaming",
		);

		const replied = nextEvent(engine, main, "message-completed");
		expect(
			await engine.execute({ type: "send-queued", conversationId: main }),
		).toEqual({ ok: true });
		await replied;
		expect(engine.conversation(main)?.queued).toBeUndefined();
		expect(engine.conversation(main)?.messages.at(-2)?.parts).toEqual([
			{ kind: "text", text: "two plus two" },
			{ kind: "sums", sums: [{ id: "s1", expression: "2 + 2", value: "4" }] },
		]);
		expect(
			await engine.execute({ type: "send-queued", conversationId: main }),
		).toMatchObject({ ok: false, error: { code: "nothing-queued" } });
	});
	test("what is heard is never saved, and a saved conversation never brings it back", async () => {
		const conversations = memoryConversationStore();
		const setup = await testAi({
			connected: true,
			responses: [fauxAssistantMessage("a reply that streams for a while")],
			fauxOptions: { tokensPerSecond: 20 },
		});
		const engine = createEngine({
			ai: setup.ai,
			library: await testLibrary(setup.ai),
			search: await testSearch(setup.ai),
			conversations,
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "say", conversationId: main, text: "hi" });
		// Saves of the messages added so far run first.
		await new Promise((resolve) => setTimeout(resolve, 20));
		let saves = 0;
		const { save } = conversations;
		conversations.save = (key, value) => {
			saves++;
			return save(key, value);
		};
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "five times",
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "five times six",
		});
		expect(saves).toBe(0);
		await completed;
		await until(() => saves > 0);

		expect(engine.conversation(main)?.listening).toBeDefined();
		expect(
			[...conversations.saved.values()].every(
				(saved) => !("listening" in saved.conversation),
			),
		).toBe(true);
		const listening = { words: "five times six", sums: [] };
		expect(
			new ConversationLog(main, { id: main, messages: [], listening }).state,
		).toEqual({ id: main, messages: [] });
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	describe("workspace", () => {
		const workspace = {
			name: "mean",
			title: "Average of a list",
			language: "Python",
			image: "python:3.13-slim",
			files: { "main.py": "def mean(xs):\n    pass\n" },
			run: ["python3", "main.py"],
			check: {
				files: {
					"check.py": "from main import mean\nassert mean([2, 4]) == 3\n",
				},
				command: ["python3", "check.py"],
			},
		};
		const showWorkspace = fauxAssistantMessage(
			fauxToolCall("show_workspace", workspace),
			{ stopReason: "toolUse" },
		);

		test("the tutor is offered a workspace only where code can run", async () => {
			const offered = await Promise.all(
				[true, false].map(async (available) => {
					const { engine, toolNames } = await testEngine({
						responses: [fauxAssistantMessage("Hi.")],
						code: scriptedRunner(available).runner,
					});
					const completed = nextEvent(engine, main, "message-completed");
					await engine.execute({
						type: "say",
						conversationId: main,
						text: "hi",
					});
					await completed;
					return defined(toolNames[0]).includes("show_workspace");
				}),
			);
			expect(offered).toEqual([true, false]);
		});

		test("Run is read along quietly; Check runs the tutor's check next to the learner's files and asks for a reply", async () => {
			const { runner, asked, control } = scriptedRunner();
			const { engine, contexts } = await testEngine({
				responses: [
					showWorkspace,
					fauxAssistantMessage("Try it."),
					fauxAssistantMessage("Close: an empty list breaks it."),
				],
				code: runner,
			});
			let completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Let me code it.",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(
				defined(engine.conversation(main)).messages.flatMap((m) => m.parts),
			).toContainEqual({
				kind: "visual",
				name: "mean",
				title: "Average of a list",
				workspace: {
					language: "Python",
					image: workspace.image,
					files: workspace.files,
					run: workspace.run,
					check: workspace.check,
				},
			});

			const mine = {
				"main.py":
					// biome-ignore lint/security/noSecrets: Python source, not a secret.
					"def mean(xs):\n    return sum(xs) / len(xs)\nprint(mean([2, 4]))\n",
			};
			const tutorTurns = contexts.length;
			const landed = nextEvent(engine, main, "message-added");
			control.held = true;
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "run",
					files: mine,
				}),
			).toEqual({ ok: true });
			expect(defined(engine.conversation(main)).running).toEqual({
				workspace: "mean",
				mode: "run",
			});
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "run",
					files: mine,
				}),
			).toMatchObject({ ok: false, error: { code: "busy" } });
			control.held = false;
			control.finish();
			await landed;
			expect(defined(engine.conversation(main)).running).toBeUndefined();
			expect(asked[0]).toEqual({
				image: "python:3.13-slim",
				files: mine,
				command: ["python3", "main.py"],
			});
			expect(defined(engine.conversation(main)).messages.at(-1)).toMatchObject({
				role: "learner",
				parts: [
					{
						kind: "code-run",
						workspace: "mean",
						mode: "run",
						files: mine,
						result: { ok: true, exit: 0, stdout: "3.0\n" },
					},
				],
			});
			expect(contexts.length).toBe(tutorTurns);

			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "check",
					files: mine,
				}),
			).toEqual({ ok: true });
			await completed;
			expect(asked[1]).toEqual({
				image: "python:3.13-slim",
				files: { ...mine, ...workspace.check.files },
				command: ["python3", "check.py"],
			});
			const seen = defined(contexts.at(-1))
				.messages.slice(-2)
				.map((m) => m.text);
			expect(seen[0]).toContain('(I ran my code in "mean": it exited 0');
			expect(seen[0]).toContain("return sum(xs) / len(xs)");
			expect(seen[1]).toContain('(I pressed Check in "mean": the check failed');
			expect(seen[1]).toContain("AssertionError");
		});

		test("a run that breaks lands as a failed run, so the learner is not left waiting", async () => {
			const broken: CodeRunner = {
				availability: { available: true },
				run: () => Promise.reject(new Error("the VM fell over")),
			};
			const { engine } = await testEngine({
				responses: [showWorkspace, fauxAssistantMessage("Try it.")],
				code: broken,
			});
			const completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Let me code it.",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			const landed = nextEvent(engine, main, "message-added");
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "run",
					files: workspace.files,
				}),
			).toEqual({ ok: true });
			await landed;
			expect(defined(engine.conversation(main)).running).toBeUndefined();
			expect(defined(engine.conversation(main)).messages.at(-1)).toMatchObject({
				role: "learner",
				parts: [
					{
						kind: "code-run",
						result: { ok: false, error: "the VM fell over" },
					},
				],
			});
		});

		test("the tutor can run code for itself; the learner sees a card with the code and what came out", async () => {
			const { runner, asked } = scriptedRunner();
			const files = { "fall.py": "print(0.5 * 9.81 * 2 ** 2)" };
			const { engine, contexts, toolNames } = await testEngine({
				responses: [
					fauxAssistantMessage(
						fauxToolCall("run_code", {
							language: "Python",
							image: "python:3.13-slim",
							files,
							command: ["python3", "fall.py"],
							seconds: 60,
						}),
						{ stopReason: "toolUse" },
					),
					fauxAssistantMessage("It falls about 19.6 m."),
				],
				code: runner,
			});
			const completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "How far does it fall in 2 s?",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(toolNames[0]).toContain("run_code");
			expect(asked[0]).toEqual({
				image: "python:3.13-slim",
				files,
				command: ["python3", "fall.py"],
				limits: { seconds: 60 },
			});
			expect(
				defined(engine.conversation(main)).messages.flatMap((m) => m.parts),
			).toContainEqual({
				kind: "tutor-code",
				language: "Python",
				files,
				command: ["python3", "fall.py"],
				result: {
					ok: true,
					exit: 0,
					stdout: "3.0\n",
					stderr: "",
					truncated: false,
					timedOut: false,
					millis: 90,
				},
			});
			expect(defined(contexts[1]).messages.at(-1)).toEqual({
				role: "toolResult",
				text: "It exited 0 after 90 ms.\nOutput:\n```\n3.0\n```",
			});
		});

		test("runs are refused for a workspace that is not there, a file it does not have, or without a runner", async () => {
			const { engine } = await testEngine({
				responses: [showWorkspace, fauxAssistantMessage("Go.")],
				code: scriptedRunner().runner,
			});
			const completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Code.",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "nope",
					mode: "run",
					files: {},
				}),
			).toMatchObject({ ok: false, error: { code: "unknown-visual" } });
			expect(
				await engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "run",
					files: { "../x.py": "" },
				}),
			).toMatchObject({ ok: false, error: { code: "invalid-command" } });
			const none = await testEngine({ code: scriptedRunner(false).runner });
			expect(
				await none.engine.execute({
					type: "run-code",
					conversationId: main,
					workspace: "mean",
					mode: "run",
					files: {},
				}),
			).toMatchObject({
				ok: false,
				error: { code: "no-code-runner", message: "no VMs here" },
			});
		});
	});

	describe("pad", () => {
		const showPad = fauxAssistantMessage(
			fauxToolCall("show_pad", {
				name: "roots",
				title: "Solve for x",
				lines: ["x^2-5x+6=0"],
			}),
			{ stopReason: "toolUse" },
		);

		test("the tutor opens a pad with starting lines; Send shows the learner's lines and the tutor replies to them", async () => {
			const { engine, contexts, toolNames } = await testEngine({
				responses: [
					showPad,
					fauxAssistantMessage("Go ahead."),
					fauxAssistantMessage("Right: x is 2 or 3."),
				],
			});
			let completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Can I try one?",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(toolNames[0]).toContain("show_pad");
			expect(
				defined(engine.conversation(main)).messages.flatMap((m) => m.parts),
			).toContainEqual({
				kind: "visual",
				name: "roots",
				title: "Solve for x",
				pad: { lines: ["x^2-5x+6=0"] },
			});

			const lines = ["x^2-5x+6=0", "(x-2)(x-3)=0", "x=2\\text{ or }x=3"];
			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines,
				}),
			).toEqual({ ok: true });
			await completed;
			expect(
				defined(engine.conversation(main)).messages.find(
					(m) => m.role === "learner" && m.parts[0]?.kind === "pad-sent",
				),
			).toMatchObject({ parts: [{ kind: "pad-sent", pad: "roots", lines }] });
			const seen = defined(defined(contexts.at(-1)).messages.at(-1)).text;
			expect(seen).toContain('(I sent my working from the pad "roots"');
			expect(seen).toContain("2. (x-2)(x-3)=0");
		});

		// A real PNG's first bytes, which is all the engine checks.
		const png = Buffer.from([
			0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0,
		]).toString("base64");
		const drawing = {
			strokes: [
				{ pen: "ink" as const, points: [100, 100, 0.5, 140, 120, 0.6] },
			],
		};

		test("handwriting is kept as strokes for screens, and the tutor sees it as a picture next to the typed lines", async () => {
			const { engine, contexts } = await testEngine({
				responses: [
					showPad,
					fauxAssistantMessage("Go ahead."),
					fauxAssistantMessage("Nice factoring."),
				],
			});
			let completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Can I try one?",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);

			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: [],
					handwriting: { drawing, png },
				}),
			).toEqual({ ok: true });
			await completed;
			expect(
				defined(engine.conversation(main)).messages.find(
					(m) => m.parts[0]?.kind === "pad-sent",
				),
			).toMatchObject({
				role: "learner",
				parts: [{ kind: "pad-sent", pad: "roots", lines: [], drawing }],
			});
			const seen = defined(defined(contexts.at(-1)).messages.at(-1));
			expect(seen.images).toBe(1);
			expect(seen.text).toContain("handwriting");
		});

		test("each send is the whole pad: the tutor reads what changed, gets a picture only for new handwriting, and an unchanged pad is refused", async () => {
			const { engine, contexts } = await testEngine({
				responses: [
					showPad,
					fauxAssistantMessage("Go ahead."),
					fauxAssistantMessage("And?"),
					fauxAssistantMessage("Good."),
					fauxAssistantMessage("Yes."),
					fauxAssistantMessage("Better."),
					fauxAssistantMessage("Fine."),
				],
			});
			let completed = nextEvent(engine, main, "message-completed");
			await engine.execute({
				type: "say",
				conversationId: main,
				text: "Can I try one?",
			});
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);

			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=2"],
					handwriting: { drawing, png },
				}),
			).toEqual({ ok: true });
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=2"],
					handwriting: { drawing, png },
				}),
			).toMatchObject({
				ok: false,
				error: { message: "nothing changed since the last send" },
			});

			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: [],
					handwriting: { drawing, png },
				}),
			).toEqual({ ok: true });
			await completed;
			const seen = defined(defined(contexts.at(-1)).messages.at(-1));
			expect(seen.images ?? 0).toBe(0);
			expect(seen.text).toContain(
				"my handwriting is as before; I removed my typed lines",
			);
			expect(
				defined(engine.conversation(main))
					.messages.filter((m) => m.parts[0]?.kind === "pad-sent")
					.at(-1),
			).toMatchObject({ parts: [{ kind: "pad-sent", lines: [], drawing }] });

			// Handwriting the tutor already has comes without a picture; new handwriting without one is refused.
			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=3"],
					handwriting: { drawing },
				}),
			).toEqual({ ok: true });
			await completed;
			expect(defined(defined(contexts.at(-1)).messages.at(-1)).text).toContain(
				"my handwriting is as before; I typed these lines",
			);
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			const more = {
				strokes: [
					...drawing.strokes,
					{ pen: "accent" as const, points: [1, 1, 0.5] },
				],
			};
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=3"],
					handwriting: { drawing: more },
				}),
			).toMatchObject({
				ok: false,
				error: { message: "new handwriting needs its picture as a PNG" },
			});

			// Only the newest picture of the pad stays: every picture goes to the model on every turn.
			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=3"],
					handwriting: { drawing: more, png },
				}),
			).toEqual({ ok: true });
			await completed;
			expect(
				defined(contexts.at(-1)).messages.reduce(
					(sum, m) => sum + (m.images ?? 0),
					0,
				),
			).toBe(1);

			// Wiped handwriting leaves no picture behind.
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["x=3"],
				}),
			).toEqual({ ok: true });
			await completed;
			expect(
				defined(contexts.at(-1)).messages.reduce(
					(sum, m) => sum + (m.images ?? 0),
					0,
				),
			).toBe(0);
			expect(defined(defined(contexts.at(-1)).messages.at(-1)).text).toContain(
				"I wiped my handwriting off",
			);
		});

		test("a tutor that cannot see pictures is told the handwriting changed; one that can needs a PNG", async () => {
			const { engine, contexts } = await testEngine({
				responses: [
					showPad,
					fauxAssistantMessage("Go."),
					fauxAssistantMessage("Type it."),
				],
				savedAi: {
					providers: ["openrouter"],
					model: { provider: "openrouter", id: "other" },
				},
			});
			let completed = nextEvent(engine, main, "message-completed");
			await engine.execute({ type: "say", conversationId: main, text: "Pad." });
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			completed = nextEvent(engine, main, "message-completed");
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: [],
					handwriting: { drawing },
				}),
			).toEqual({ ok: true });
			await completed;
			expect(
				defined(defined(engine.conversation(main)).messages.at(-2)).parts[0],
			).toMatchObject({ kind: "pad-sent", drawing });
			expect(
				defined(defined(contexts.at(-1)).messages.at(-1)).images ?? 0,
			).toBe(0);
			expect(defined(defined(contexts.at(-1)).messages.at(-1)).text).toContain(
				"your model cannot see pictures",
			);
			const sees = await testEngine({
				responses: [showPad, fauxAssistantMessage("Go.")],
			});
			const shown = nextEvent(sees.engine, main, "message-completed");
			await sees.engine.execute({
				type: "say",
				conversationId: main,
				text: "Pad.",
			});
			await shown;
			await until(
				() =>
					!defined(sees.engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(
				await sees.engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: [],
					handwriting: {
						drawing,
						png: Buffer.from("not a picture").toString("base64"),
					},
				}),
			).toMatchObject({ ok: false, error: { code: "invalid-command" } });
		});

		test("sending is refused for a pad that is not there, or an empty pad", async () => {
			const { engine } = await testEngine({
				responses: [showPad, fauxAssistantMessage("Go.")],
			});
			const completed = nextEvent(engine, main, "message-completed");
			await engine.execute({ type: "say", conversationId: main, text: "Pad." });
			await completed;
			await until(
				() =>
					!defined(engine.conversation(main)).messages.some(
						(m) => m.status === "streaming",
					),
			);
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "nope",
					lines: ["x"],
				}),
			).toMatchObject({ ok: false, error: { code: "unknown-visual" } });
			expect(
				await engine.execute({
					type: "send-pad",
					conversationId: main,
					pad: "roots",
					lines: ["", "  "],
				}),
			).toMatchObject({ ok: false, error: { code: "invalid-command" } });
		});
	});
});

/** Resolves once `condition` holds, checking every few milliseconds; fails after two seconds. */
describe("tidied words", () => {
	const tidyReply = (text: string) =>
		fauxAssistantMessage(fauxToolCall("show_tidied", { text }), {
			stopReason: "toolUse",
		});

	test("a spoken message shows tidied words once they are ready, and the tutor keeps the words as heard", async () => {
		const { engine, contexts, tidyPrompts } = await testEngine({
			tidies: [tidyReply("I think it's 81.")],
			responses: [fauxAssistantMessage("Yes.")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "um so I think uh it's like 81",
		});
		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		await replied;
		await until(
			() =>
				engine.conversation(main)?.messages[1]?.parts[0]?.kind === "text" &&
				"tidied" in defined(engine.conversation(main)?.messages[1]?.parts[0]),
		);

		expect(engine.conversation(main)?.messages[1]?.parts[0]).toEqual({
			kind: "text",
			text: "um so I think uh it's like 81",
			tidied: "I think it's 81.",
		});
		expect(tidyPrompts[0]).toContain("um so I think uh it's like 81");
		expect(defined(contexts[0]).messages.at(-1)).toEqual({
			role: "user",
			text: "(Spoken; as the app heard it:) um so I think uh it's like 81",
		});
	});

	test.each([
		[
			"the same words",
			[
				fauxAssistantMessage(fauxToolCall("show_tidied", { text: "it's 81" }), {
					stopReason: "toolUse",
				}),
			],
		],
		["a failing model", []],
	])("%s leave the words as heard", async (_name, tidies) => {
		const { engine, tidyPrompts } = await testEngine({
			tidies,
			responses: [fauxAssistantMessage("Yes.")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's 81",
		});
		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		await replied;
		await until(() => tidyPrompts.length > 0);
		await new Promise((resolve) => setTimeout(resolve, 20));

		expect(engine.conversation(main)?.messages[1]?.parts[0]).toEqual({
			kind: "text",
			text: "it's 81",
		});
	});

	test("typed messages are never tidied", async () => {
		const { engine, tidyPrompts } = await testEngine({
			responses: [fauxAssistantMessage("Hi.")],
		});
		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "say", conversationId: main, text: "um hi" });
		await replied;
		expect(tidyPrompts).toEqual([]);
	});
});

describe("voice on an open question card", () => {
	const ask =
		":::ask[Your guess]{#q1 answer=number}\nBy what factor does the SE shrink when n quadruples?\n:::";
	const answerReply = (draft: string, from = "") =>
		fauxAssistantMessage(fauxToolCall("show_answer", { draft, from }), {
			stopReason: "toolUse",
		});
	/** An engine whose tutor has just asked q1. */
	async function asked(options: Parameters<typeof testEngine>[0] = {}) {
		const tested = await testEngine({
			...options,
			responses: [fauxAssistantMessage(ask), ...(options.responses ?? [])],
		});
		const completed = nextEvent(tested.engine, main, "message-completed");
		await tested.engine.execute({
			type: "say",
			conversationId: main,
			text: "Quiz me.",
		});
		await completed;
		return tested;
	}
	const live = (engine: Engine) => engine.conversation(main)?.listening?.answer;
	const kept = (engine: Engine) => engine.conversation(main)?.answerDrafts?.q1;
	const lastParts = (engine: Engine) =>
		engine.conversation(main)?.messages.at(-2)?.parts;

	test("talking fills the open card's live draft, with the words it came from", async () => {
		const { engine, answerPrompts } = await asked({
			answers: [answerReply("2", "it halves, so two")],
		});

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "um I think it halves, so two",
		});
		expect(live(engine)).toMatchObject({ ask: "q1" });
		await until(() => live(engine)?.draft === "2");

		expect(live(engine)).toEqual({
			ask: "q1",
			draft: "2",
			from: "it halves, so two",
		});
		expect(answerPrompts[0]).toContain(
			"By what factor does the SE shrink when n quadruples?",
		);
		expect(answerPrompts[0]).toContain("number");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("a number said in words becomes digits", async () => {
		const { engine } = await asked({ answers: [answerReply("two", "two")] });
		await engine.execute({ type: "hear", conversationId: main, words: "two" });
		await until(() => live(engine)?.draft !== undefined);
		expect(live(engine)?.draft).toBe("2");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("a sum worked out from the words goes into the draft without being said again", async () => {
		const sumsReply = fauxAssistantMessage(
			fauxToolCall("show_sums", {
				sums: [{ id: "s1", expr: "12 * 9", label: "crates" }],
			}),
			{ stopReason: "toolUse" },
		);
		const { engine, answerPrompts } = await asked({
			sums: [sumsReply],
			answers: [
				answerReply("108", "so that's it"),
				answerReply("108", "so that's it"),
			],
		});

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twelve crates of nine, so that's it",
		});
		await until(
			() =>
				live(engine)?.draft === "108" &&
				answerPrompts.at(-1)?.includes("= 108") === true,
		);

		expect(answerPrompts.at(-1)).toContain(
			"Sums the app worked out from it:\n- crates: 12 × 9 = 108",
		);
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("a lock that points at a sum waits for that sum before it reads the draft", async () => {
		const { engine } = await asked({
			sums: [
				fauxAssistantMessage(
					fauxToolCall("show_sums", {
						sums: [{ id: "s1", expr: "12 * 9", label: "crates" }],
					}),
					{ stopReason: "toolUse" },
				),
			],
			// The draft can only come from the sum: without it there is no answer yet.
			answers: (prompt: string) =>
				prompt.includes("= 108")
					? answerReply("108", "so you fill that in")
					: answerReply(""),
			responses: [fauxAssistantMessage("Why 108?")],
		});
		const replied = nextEvent(engine, main, "message-completed");

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twelve crates of nine, so you fill that in, lock it in",
		});
		await replied;

		expect(lastParts(engine)?.[0]).toMatchObject({
			kind: "answer",
			ask: "q1",
			text: "108",
		});
	});

	test("a said I don't know shows on the card and locks only when they say lock it in", async () => {
		const dontKnow = fauxAssistantMessage(
			fauxToolCall("show_answer", { draft: "", from: "", dontKnow: true }),
			{ stopReason: "toolUse" },
		);
		const { engine, contexts } = await asked({
			answers: [dontKnow, dontKnow],
			responses: [fauxAssistantMessage("Let's work it out together.")],
		});

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "I can't remember it, so I don't know",
		});
		await until(() => live(engine)?.dontKnow === true);
		expect(live(engine)).toEqual({ ask: "q1", dontKnow: true });
		expect(engine.conversation(main)?.messages.at(-1)?.role).toBe("tutor");

		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "I can't remember it, so I don't know. Lock it in.",
		});
		await replied;

		expect(lastParts(engine)?.[0]).toMatchObject({
			kind: "answer",
			ask: "q1",
			text: "",
			dontKnow: true,
		});
		expect(defined(contexts.at(-1)).messages.at(-1)?.text).toContain(
			"(My locked answer to q1: I don't know.)",
		);
	});

	test("a said I don't know stays on the card when the learner taps stop, and locks from there", async () => {
		const dontKnow = fauxAssistantMessage(
			fauxToolCall("show_answer", { draft: "", from: "", dontKnow: true }),
			{ stopReason: "toolUse" },
		);
		const { engine, contexts } = await asked({
			answers: [dontKnow],
			responses: [fauxAssistantMessage("Let's work it out together.")],
		});
		await engine.execute({
			type: "draft-answer",
			conversationId: main,
			ask: "q1",
			text: "5",
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "no idea, I don't know",
		});
		await until(() => live(engine)?.dontKnow === true);

		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		expect(kept(engine)).toEqual({ dontKnow: true });

		const replied = nextEvent(engine, main, "message-completed");
		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q1",
				text: "",
				dontKnow: true,
			}),
		).toEqual({ ok: true });
		await replied;
		expect(kept(engine)).toBeUndefined();
		expect(lastParts(engine)?.[0]).toMatchObject({
			kind: "answer",
			ask: "q1",
			text: "",
			dontKnow: true,
		});
		expect(defined(contexts.at(-1)).messages.at(-1)?.text).toContain(
			"(My locked answer to q1: I don't know.)",
		);
	});

	test("a kept I don't know locks when the learner later says lock it in", async () => {
		const dontKnow = fauxAssistantMessage(
			fauxToolCall("show_answer", { draft: "", from: "", dontKnow: true }),
			{ stopReason: "toolUse" },
		);
		const { engine } = await asked({
			answers: [dontKnow, answerReply(""), answerReply("")],
			responses: [fauxAssistantMessage("Let's work it out together.")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "I don't know",
		});
		await until(() => live(engine)?.dontKnow === true);
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		expect(kept(engine)).toEqual({ dontKnow: true });

		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "lock it in",
		});
		await replied;
		expect(lastParts(engine)?.[0]).toMatchObject({
			kind: "answer",
			ask: "q1",
			text: "",
			dontKnow: true,
		});
	});

	test("without an open card nothing is drafted", async () => {
		const { engine, answerPrompts } = await testEngine();
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "twenty seven times three",
		});
		expect(live(engine)).toBeUndefined();
		expect(answerPrompts).toEqual([]);
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("a card that arrives while the learner talks is filled from then on", async () => {
		const { engine } = await testEngine({
			responses: [fauxAssistantMessage(`Let's see.\n\n${ask}`)],
			answers: [answerReply("2", "two")],
			fauxOptions: { tokensPerSecond: 40 },
		});
		const completed = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "say",
			conversationId: main,
			text: "Quiz me.",
		});
		await engine.execute({ type: "hear", conversationId: main, words: "hmm" });
		expect(live(engine)).toBeUndefined();
		await completed;

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "hmm, two",
		});
		await until(() => live(engine)?.draft === "2");
		expect(live(engine)?.ask).toBe("q1");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("saying lock it in locks the newest draft by itself, the words go along, and the tutor replies", async () => {
		const { engine, contexts } = await asked({
			answers: [answerReply("2", "it's two")],
			responses: [fauxAssistantMessage("Why two?")],
		});
		const replied = nextEvent(engine, main, "message-completed");

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's two, lock it in",
		});
		await replied;

		const conversation = defined(engine.conversation(main));
		expect(conversation.listening).toBeUndefined();
		expect(lastParts(engine)).toEqual([
			{ kind: "answer", ask: "q1", text: "2", said: "it's two" },
		]);
		expect(defined(contexts.at(-1)).messages.at(-1)).toEqual({
			role: "user",
			text: "(My locked answer to q1: 2)\n(Spoken; as the app heard it:) it's two",
		});
	});

	test("a lock phrase they go on talking from is not a lock", async () => {
		const { engine } = await asked({
			answers: [answerReply("200", "200"), answerReply("300", "300")],
			fauxOptions: { tokensPerSecond: 40 },
		});

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "200, but my final answer",
		});
		expect(live(engine)?.locking).toBeUndefined();
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "200, but my final answer is 300",
		});
		await until(
			() =>
				live(engine)?.locking === undefined && live(engine)?.draft === "300",
		);

		expect(engine.conversation(main)?.messages.at(-1)?.role).toBe("tutor");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("what the recognizer still sends after a lock does not open the turn again", async () => {
		const { engine } = await asked({
			answers: [answerReply("2", "it's two")],
			responses: [fauxAssistantMessage("Why two?")],
		});
		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's two, lock it in",
		});
		await replied;

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's two, lock it in.",
		});
		expect(engine.conversation(main)?.listening).toBeUndefined();
		await engine.execute({ type: "hear", conversationId: main, words: "" });
		expect(engine.conversation(main)?.listening).toEqual({
			words: "",
			sums: [],
		});
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("a lock they say shows at once, and words after it are not part of the turn", async () => {
		const { engine } = await asked({
			answers: [answerReply("2", "it's two")],
			responses: [fauxAssistantMessage("Why two?")],
			fauxOptions: { tokensPerSecond: 40 },
		});
		const replied = nextEvent(engine, main, "message-completed");

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's two, lock it in",
		});
		expect(live(engine)?.locking).toBe(true);
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "it's two, lock it in. Lock it in",
		});
		await replied;

		expect(lastParts(engine)).toEqual([
			{ kind: "answer", ask: "q1", text: "2", said: "it's two" },
		]);
	});

	test("Lock in while talking takes the words being said along and ends the turn", async () => {
		const { engine } = await asked({
			answers: [answerReply("2", "two")],
			responses: [fauxAssistantMessage("Why two?")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "I think two, because it halves",
		});
		const replied = nextEvent(engine, main, "message-completed");

		expect(
			await engine.execute({
				type: "answer",
				conversationId: main,
				ask: "q1",
				text: "2",
			}),
		).toEqual({ ok: true });
		await replied;

		expect(engine.conversation(main)?.listening).toBeUndefined();
		expect(lastParts(engine)).toEqual([
			{
				kind: "answer",
				ask: "q1",
				text: "2",
				said: "I think two, because it halves",
			},
		]);
	});

	test("lock it in locks what the learner typed when nothing was heard", async () => {
		const { engine } = await asked({
			answers: [answerReply("")],
			responses: [fauxAssistantMessage("Why 250?")],
		});
		expect(
			await engine.execute({
				type: "draft-answer",
				conversationId: main,
				ask: "q1",
				text: "250",
			}),
		).toEqual({ ok: true });
		const replied = nextEvent(engine, main, "message-completed");

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "lock it in",
		});
		await replied;

		expect(lastParts(engine)).toEqual([
			{ kind: "answer", ask: "q1", text: "250" },
		]);
		expect(kept(engine)).toBeUndefined();
	});

	test("lock it in with nothing on the card keeps listening, and the journal says why", async () => {
		const journal = memoryJournal();
		const { engine } = await asked({ answers: [answerReply("")], journal });
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "lock it in",
		});
		await until(() => journal.entries.some((e) => e.kind === "decision"));
		expect(engine.conversation(main)?.listening?.words).toBe("lock it in");
		expect(journal.entries).toContainEqual(
			expect.objectContaining({
				kind: "decision",
				what: "a said lock did not lock",
				details: expect.objectContaining({ heard: "lock it in" }),
			}),
		);
		expect(journal.entries).toContainEqual(
			expect.objectContaining({
				kind: "command",
				command: { type: "hear", conversationId: main, words: "lock it in" },
				result: { ok: true },
			}),
		);
		expect(journal.entries).toContainEqual(
			expect.objectContaining({
				kind: "model-call",
				tools: ["show_answer"],
				outcome: expect.objectContaining({ ended: "reply" }),
			}),
		);
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
	});

	test("stopping with a card open fills its draft and queues the words; Lock in takes them along", async () => {
		const { engine, contexts } = await asked({
			answers: [answerReply("2", "maybe two")],
			responses: [fauxAssistantMessage("Why two?")],
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "hmm, maybe two",
		});
		await until(() => live(engine)?.draft === "2");

		expect(
			await engine.execute({
				type: "stop-hearing",
				conversationId: main,
				send: true,
			}),
		).toEqual({ ok: true });
		expect(engine.conversation(main)?.listening).toBeUndefined();
		expect(kept(engine)).toEqual({ text: "2" });
		expect(engine.conversation(main)?.queued).toEqual({
			words: "hmm, maybe two",
			sums: [],
		});
		expect(engine.conversation(main)?.messages.map((m) => m.role)).toEqual([
			"tutor",
			"learner",
			"tutor",
		]);

		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({
			type: "answer",
			conversationId: main,
			ask: "q1",
			text: "2.5",
		});
		await replied;
		expect(lastParts(engine)).toEqual([
			{ kind: "answer", ask: "q1", text: "2.5", said: "hmm, maybe two" },
		]);
		expect(engine.conversation(main)?.queued).toBeUndefined();
		expect(defined(contexts.at(-1)).messages.at(-1)).toEqual({
			role: "user",
			text: "(My locked answer to q1: 2.5)\n(Spoken; as the app heard it:) hmm, maybe two",
		});
	});
	test("talking more adds to the queue, and the card's draft starts the next spoken turn", async () => {
		const { engine, answerPrompts } = await asked({
			answers: [answerReply("2", "two"), answerReply("2.5", "")],
		});
		await engine.execute({ type: "hear", conversationId: main, words: "two" });
		await until(() => live(engine)?.draft === "2");
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});

		await engine.execute({
			type: "draft-answer",
			conversationId: main,
			ask: "q1",
			text: "2.5",
		});
		expect(kept(engine)).toEqual({ text: "2.5" });

		await engine.execute({ type: "hear", conversationId: main, words: "hmm" });
		expect(live(engine)).toEqual({ ask: "q1", draft: "2.5" });
		await until(() => answerPrompts.length === 2);
		expect(answerPrompts[1]).toContain('Current draft: "2.5"');
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		expect(engine.conversation(main)?.queued?.words).toBe("two hmm");
		expect(kept(engine)).toEqual({ text: "2.5" });
	});
	test("dropping the words leaves the card's draft and the queue as they were", async () => {
		const { engine } = await asked({
			answers: [answerReply("2", "maybe two")],
		});
		await engine.execute({
			type: "draft-answer",
			conversationId: main,
			ask: "q1",
			text: "5",
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "maybe two",
		});
		await until(() => live(engine)?.draft === "2");

		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: false,
		});
		expect(kept(engine)).toEqual({ text: "5" });
		expect(engine.conversation(main)?.queued).toBeUndefined();
	});
	test("words with no answer in them queue while a card is open, and can be sent or dropped", async () => {
		const { engine } = await asked({
			answers: [answerReply("5"), answerReply("")],
			responses: [fauxAssistantMessage("The standard error.")],
		});
		await engine.execute({
			type: "draft-answer",
			conversationId: main,
			ask: "q1",
			text: "5",
		});
		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "what does SE mean?",
		});
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});

		expect(engine.conversation(main)?.queued).toEqual({
			words: "what does SE mean?",
			sums: [],
		});
		expect(kept(engine)).toEqual({ text: "5" });
		const replied = nextEvent(engine, main, "message-completed");
		await engine.execute({ type: "send-queued", conversationId: main });
		await replied;
		expect(lastParts(engine)).toEqual([
			{ kind: "text", text: "what does SE mean?" },
		]);

		await engine.execute({
			type: "hear",
			conversationId: main,
			words: "never mind",
		});
		await engine.execute({
			type: "stop-hearing",
			conversationId: main,
			send: true,
		});
		expect(engine.conversation(main)?.queued?.words).toBe("never mind");
		await engine.execute({ type: "drop-queued", conversationId: main });
		expect(engine.conversation(main)?.queued).toBeUndefined();
	});
	test("a draft is only for a question that was asked and is still open", async () => {
		const { engine } = await asked();
		expect(
			await engine.execute({
				type: "draft-answer",
				conversationId: main,
				ask: "q9",
				text: "1",
			}),
		).toMatchObject({ ok: false, error: { code: "unknown-ask" } });
		await engine.execute({
			type: "draft-answer",
			conversationId: main,
			ask: "q1",
			text: "",
		});
		expect(engine.conversation(main)?.answerDrafts).toBeUndefined();
	});
});

async function until(condition: () => boolean): Promise<void> {
	for (let waited = 0; !condition(); waited += 5) {
		if (waited > 2000) {
			throw new Error("timed out waiting");
		}
		// biome-ignore lint/performance/noAwaitInLoops: polling: each check comes a few milliseconds after the one before.
		await new Promise((resolve) => setTimeout(resolve, 5));
	}
}
