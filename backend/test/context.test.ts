// What the tutor and memory's judge are sent: a studied text stays in view however long the
// lesson gets, and the app's hidden opening note is never passed off as the learner's words.

import { beforeEach, describe, expect, test } from "bun:test";
import type { LanguageModelV4Prompt } from "@ai-sdk/provider";
import { api } from "../convex/_generated/api.js";
import {
	scriptedJudgePrompts,
	scriptedPrompts,
	scriptedReply,
} from "../convex/scripted.ts";
import { tutor } from "../convex/tutor.ts";
import { signIn, testBackend } from "./setup.ts";

type Backend = Awaited<ReturnType<typeof testBackend>>;
type Learner = ReturnType<Backend["withIdentity"]>;

const secret = "The Zorblatt valve opens at 40 kPa.";

beforeEach(() => {
	process.env.TUTOR_SCRIPT = "1";
	scriptedPrompts.length = 0;
	scriptedJudgePrompts.length = 0;
});

/** Lets the scheduled reply run; the scripted model streams on real timers. */
async function settle(t: Backend) {
	await Bun.sleep(10);
	await t.finishInProgressScheduledFunctions();
}

async function say(t: Backend, as: Learner, threadId: string, text: string) {
	await as.mutation(api.lessons.send, { threadId, text });
	await settle(t);
}

async function study(t: Backend, as: Learner) {
	const { id } = await as.mutation(api.materials.create, {
		saveKey: "save-0001",
		title: "Valves",
		text: secret,
	});
	const { threadId } = await as.mutation(api.materials.study, {
		id,
		launchKey: "launch-0001",
		provider: "openrouter",
	});
	await settle(t);
	return threadId;
}

/** Adds past exchanges to a lesson, four messages each: an answer, a grade and the reply. */
const goesOn = (
	t: Backend,
	userId: string,
	threadId: string,
	exchanges: number,
) =>
	t.run(async (ctx) => {
		for (let i = 0; i < exchanges; i++) {
			const toolCallId = `grade-${i}`;
			await tutor.saveMessages(ctx, {
				threadId,
				userId,
				skipEmbeddings: true,
				messages: [
					{ role: "user", content: `Answer ${i}` },
					{
						role: "assistant",
						content: [
							{
								type: "tool-call",
								toolCallId,
								toolName: "grade",
								input: { idea: "valves", grade: "good" },
							},
						],
					},
					{
						role: "tool",
						content: [
							{
								type: "tool-result",
								toolCallId,
								toolName: "grade",
								output: { type: "text", value: "Graded." },
							},
						],
					},
					{ role: "assistant", content: `Reply ${i}` },
				],
			});
		}
	});

const lastPrompt = () => scriptedPrompts.at(-1) as LanguageModelV4Prompt;

/** The text parts of a prompt's messages, by message. */
const textsOf = (prompt: LanguageModelV4Prompt) =>
	prompt.map((m) =>
		typeof m.content === "string"
			? m.content
			: m.content.map((p) => (p.type === "text" ? p.text : "")).join("\n"),
	);

const callsIn = (prompt: LanguageModelV4Prompt, type: string) =>
	prompt.flatMap((m) =>
		typeof m.content === "string"
			? []
			: m.content.flatMap((p) =>
					p.type === type && "toolCallId" in p ? [p.toolCallId] : [],
				),
	);

describe("a long lesson on a material", () => {
	test("keeps the text in view exactly once as its first messages drop out", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const threadId = await study(t, ada.as);
		const opening = textsOf(lastPrompt())[1];
		// The opening, its reply and 24 exchanges: 98 of the 100 messages the Agent sends, which it
		// rounds up to whole exchanges.
		await goesOn(t, ada.userId, threadId, 24);

		const afterOpening: (string | undefined)[] = [];
		for (const text of ["One more", "And another", "And the last"]) {
			await say(t, ada.as, threadId, text);
			const texts = textsOf(lastPrompt());
			expect(texts.filter((x) => x.includes(secret))).toHaveLength(1);
			expect(texts[1]).toStartWith(opening as string);
			expect(texts.at(-1)).toBe(text);
			afterOpening.push(texts[2]);
			// Every graded answer still in view keeps its call and its result.
			const calls = callsIn(lastPrompt(), "tool-call");
			expect(calls.length).toBeGreaterThan(20);
			expect(callsIn(lastPrompt(), "tool-result")).toEqual(calls);
		}
		// The turns above crossed the edge: the lesson's first exchange went out of view.
		expect(afterOpening[0]).toBe(scriptedReply);
		expect(afterOpening.at(-1)).toBe("Answer 0");
		// Once it did, the tutor is told that the lesson is under way.
		expect(textsOf(lastPrompt())[1]).toContain("Carry on from the messages");
	});

	test("keeps the text after the material is removed", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const threadId = await study(t, ada.as);
		await goesOn(t, ada.userId, threadId, 30);
		const [material] = (await ada.as.query(api.materials.list, {})).materials;
		if (!material) throw new Error("No material");
		await ada.as.mutation(api.materials.remove, { id: material.id });

		await say(t, ada.as, threadId, "Still there?");
		const texts = textsOf(lastPrompt());
		expect(texts.filter((x) => x.includes(secret))).toHaveLength(1);
	});

	test("a lesson the learner opened sends its latest messages and nothing else", async () => {
		const t = await testBackend();
		const ada = await signIn(t, "ada@example.test");
		const threadId = await ada.as.mutation(api.lessons.start, {
			provider: "openrouter",
		});
		await goesOn(t, ada.userId, threadId, 30);
		await say(t, ada.as, threadId, "Go on");
		const texts = textsOf(lastPrompt());
		expect(texts[1]).toStartWith("Answer ");
		expect(texts.join("\n")).not.toContain("Note from the app");
	});
});

describe("what memory's judge reads", () => {
	const judged = () => textsOf(scriptedJudgePrompts.at(-1) ?? []).join("\n");
	/** A few alike, because a judge is only asked when there is something to choose. */
	const note = async (as: Learner, key: string) => {
		for (let i = 0; i < 8; i++) {
			await as.mutation(api.notes.save, {
				key: `${key} ${i}`,
				text: "Mixes up valve pressure",
			});
		}
	};

	/** The judge saw the tutor's words before the message, and nothing from the app. */
	function expectOnlyWhatWasSaid(message: string) {
		expect(judged()).toContain(`The learner's message:\n${message}`);
		expect(judged()).toContain(`assistant: ${scriptedReply}`);
		expect(judged()).not.toContain("from the app");
	}

	test("a studied text is not in it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		await note(ada, "valves");
		const threadId = await study(t, ada);
		expect(scriptedJudgePrompts).toEqual([]);

		await say(t, ada, threadId, "Is it the valve pressure?");
		expectOnlyWhatWasSaid("Is it the valve pressure?");
		expect(judged()).not.toContain("Zorblatt");
	});

	test("the notes that open a home visit and the lesson it starts are not in it", async () => {
		const t = await testBackend();
		const { as: ada } = await signIn(t, "ada@example.test");
		const { threadId: visit } = await ada.mutation(api.home.open, {
			visitKey: "visit-0001",
			provider: "openrouter",
		});
		await settle(t);
		await note(ada, "valves");
		await ada.mutation(api.home.send, {
			threadId: visit,
			text: "More on valve pressure",
		});
		await settle(t);
		expectOnlyWhatWasSaid("More on valve pressure");

		const next = await ada.query(api.home.next, { threadId: visit });
		const { threadId } = await ada.mutation(api.home.startLesson, {
			threadId: visit,
			proposalId: next?.proposalId ?? "",
		});
		await settle(t);
		// A note the lesson has not shown yet, so the judge is asked again.
		await note(ada, "gauges");
		await say(t, ada, threadId, "Is it valve pressure?");
		expectOnlyWhatWasSaid("Is it valve pressure?");
	});
});
