import { describe, expect, test } from "bun:test";
import type {
	AssistantMessage,
	AssistantMessageEvent,
	Context,
} from "@earendil-works/pi-ai";
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import { regionId } from "@flawlezz/protocol";
import type { TutorModel } from "../model.ts";
import type { Section } from "./extract.ts";
import {
	type Idea,
	type KnownMap,
	ReadFailure,
	readSection,
} from "./reader.ts";

const idea = (title: string, more: Partial<Idea> = {}): Idea => ({
	title,
	summary: `About ${title}.`,
	region: "Sampling",
	island: "Statistics",
	needs: [],
	...more,
});

/** A model that streams `events` and records the context it was given. */
function modelOf(events: AssistantMessageEvent[]) {
	const seen: Context[] = [];
	const model: TutorModel = async function* (context) {
		seen.push(context);
		yield* events;
	};
	return { model, seen };
}

const done = (message: AssistantMessage): AssistantMessageEvent => ({
	type: "done",
	reason: "stop",
	message,
});
const toolReply = (input: unknown, cost = 0) => {
	const message = fauxAssistantMessage(
		fauxToolCall("note_ideas", input as never),
	);
	return {
		...message,
		usage: { ...message.usage, cost: { ...message.usage.cost, total: cost } },
	};
};
const textReply = (text: string) => fauxAssistantMessage(fauxText(text));

const section: Section = { where: "Pages 1 to 3", text: "Material text." };
const none: KnownMap = { titles: [], regions: [] };
const read = (events: AssistantMessageEvent[], known = none, part = section) =>
	readSection(modelOf(events).model, part, known, new AbortController().signal);

describe("readSection", () => {
	test("returns the ideas the model noted with the tool, and what it cost", async () => {
		const ideas = [idea("Mean"), idea("Variance", { needs: ["Mean"] })];
		expect(await read([done(toolReply({ ideas }, 0.02))])).toEqual({
			ideas,
			cost: 0.02,
		});
	});

	test("an empty list is a part that teaches nothing", async () => {
		expect((await read([done(toolReply({ ideas: [] }))])).ideas).toEqual([]);
	});

	test("leaves out each idea that breaks the schema and keeps the rest", async () => {
		const good = idea("Mean");
		const ideas = await read([
			done(
				toolReply({
					ideas: [
						good,
						idea(""),
						idea("t".repeat(121)),
						{ ...idea("No island"), island: undefined },
						idea("Summary too long", { summary: "s".repeat(601) }),
						idea("Too many needs", { needs: new Array(9).fill("Mean") }),
						idea("A need not text", { needs: [1 as never] }),
						"Mean",
						null,
						idea("统计 🙂 Ελληνικά"),
					],
				}),
			),
		]);
		expect(ideas.ideas).toEqual([good, idea("统计 🙂 Ελληνικά")]);
	});

	test("reads ideas a model wrote as JSON among words instead of calling the tool", async () => {
		const ideas = [idea("Mean")];
		const json = JSON.stringify({ ideas });
		const texts = [
			json,
			`Here are the ideas:\n\`\`\`json\n${json}\n\`\`\``,
			`For the set {1, 2, 3} the mean is 2. ${json}`,
			`${json} I hope {this} helps.`,
			`{not json} then ${JSON.stringify({ other: 1 })} then ${json}`,
		];
		const reads = await Promise.all(
			texts.map((text) => read([done(textReply(text))])),
		);
		expect(reads.map((r) => r.ideas)).toEqual(texts.map(() => ideas));
	});

	test("braces inside the JSON's strings do not end it", async () => {
		const ideas = [
			idea("Set notation", { summary: "Write a set as {a, b} or }{." }),
		];
		const text = `Ideas: ${JSON.stringify({ ideas })}`;
		expect((await read([done(textReply(text))])).ideas).toEqual(ideas);
	});

	test("a reply with no ideas fails the read", async () => {
		const messages = [
			textReply("I could not find anything."),
			textReply('{"ideas": [ broken'),
			textReply('{"ideas": "Mean"}'),
			textReply("{}"),
			textReply(""),
			toolReply({ ideas: "Mean" }),
			toolReply({}),
		];
		await Promise.all(
			messages.map((message) =>
				expect(read([done(message)])).rejects.toThrow(
					new ReadFailure("the model did not note any ideas"),
				),
			),
		);
	});

	test("a provider error fails the read with the provider's words", async () => {
		const error = {
			...fauxAssistantMessage(""),
			stopReason: "error" as const,
			errorMessage: "rate limited",
		};
		await expect(
			read([{ type: "error", reason: "error", error }]),
		).rejects.toThrow(new ReadFailure("rate limited"));
		await expect(
			read([
				{
					type: "error",
					reason: "error",
					error: fauxAssistantMessage(""),
				},
			]),
		).rejects.toThrow(new ReadFailure("the model stopped"));
	});

	test("a stream that ends before it is done fails the read", async () => {
		await expect(read([])).rejects.toThrow(
			new ReadFailure("the model stopped before it finished"),
		);
	});

	test("the model is told the islands with their regions, the ideas found, and the part", async () => {
		const { model, seen } = modelOf([done(toolReply({ ideas: [] }))]);
		await readSection(
			model,
			section,
			{
				titles: ["Mean", "Gemiddelde 统计"],
				regions: [
					{ id: regionId("r1"), name: "Sampling", island: "Statistics" },
					{ id: regionId("r2"), name: "Routing", island: "Networking" },
					{ id: regionId("r3"), name: "Testing", island: "Statistics" },
				],
			},
			new AbortController().signal,
		);
		const [context] = seen;
		expect(context?.tools?.map((tool) => tool.name)).toEqual(["note_ideas"]);
		expect(context?.messages[0]?.content).toBe(
			[
				"Islands and their regions so far:\n- Statistics: Sampling, Testing\n- Networking: Routing",
				"Ideas already found:\n- Mean\n- Gemiddelde 统计",
				"This part: Pages 1 to 3.",
				"Material text.",
			].join("\n\n"),
		);
	});

	test("an empty map is said so, and a picture is shown with the words beside it", async () => {
		const { model, seen } = modelOf([done(toolReply({ ideas: [] }))]);
		const image = { data: "AQID", mimeType: "image/png" };
		await readSection(
			model,
			{ where: "The picture", image },
			none,
			new AbortController().signal,
		);
		expect(seen[0]?.messages[0]?.content).toEqual([
			{ type: "image", ...image },
			{
				type: "text",
				text: "No islands yet.\n\nNo ideas found yet.\n\nThis part: The picture.",
			},
		]);
	});
});
