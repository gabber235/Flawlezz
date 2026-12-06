// biome-ignore-all lint/style/useFilenamingConvention: the test is named after ConversationPane.tsx, the module it tests
import { describe, expect, test } from "bun:test";
import {
	conversationId,
	emptyConversation,
	emptyLibrary,
	messageId,
	type VisualPart,
} from "@flawlezz/protocol";
import { renderToStaticMarkup } from "react-dom/server";
import type { EngineClient } from "../engine/client.ts";
import { ConversationPane, keepsFollowing } from "./ConversationPane.tsx";
import { VisualSlot } from "./VisualSlot.tsx";

const disabledSend =
	/<button type="submit" class="press-button" disabled="">Send/;
const disabledAdd = /class="composer-add" disabled=""/;

const pane = (readOnly?: boolean) =>
	renderToStaticMarkup(
		<ConversationPane
			client={{} as EngineClient}
			conversationId={conversationId("main")}
			library={emptyLibrary}
			{...(readOnly === undefined ? {} : { readOnly })}
		/>,
	);

describe("ConversationPane", () => {
	test("before the engine is reached the chat is empty and nothing can be sent", () => {
		const out = pane();
		expect(out).toContain('<div class="chat-column"></div>');
		expect(out).toContain('aria-busy="false"');
		expect(out).toMatch(disabledSend);
		expect(out).toMatch(disabledAdd);
		expect(out).not.toContain("chat-notice");
		expect(out).toContain('<div class="visual-slot"></div>');
	});

	test("an earlier chat is for reading only, without a composer", () => {
		expect(pane(true)).not.toContain("composer");
	});
});

describe("keepsFollowing", () => {
	test("near the bottom the log follows new messages", () => {
		expect(keepsFollowing(false, { from: 500, to: 520, gap: 10 })).toBe(true);
	});

	test("the learner scrolling up to read stops it", () => {
		expect(keepsFollowing(true, { from: 500, to: 300, gap: 240 })).toBe(false);
	});

	test("content that grew after the log followed it does not stop it", () => {
		// The log scrolled down to the bottom, and more content arrived before the event did.
		expect(keepsFollowing(true, { from: 400, to: 537, gap: 133 })).toBe(true);
	});

	test("scrolling down short of the bottom keeps a learner who was reading back where they are", () => {
		expect(keepsFollowing(false, { from: 200, to: 300, gap: 300 })).toBe(false);
	});
});

const mapPart: VisualPart = {
	kind: "visual",
	name: "map",
	title: "Where you stand",
	map: { focus: [] },
};

const noop = () => undefined;
const ok = async () => true;

const renderSlot = (closing: boolean, withVisual = true) => {
	const id = conversationId("main");
	const msgId = messageId("v1");
	const conversation = {
		...emptyConversation(id),
		messages: [
			{
				id: msgId,
				role: "tutor" as const,
				status: "complete" as const,
				parts: [mapPart],
			},
		],
	};
	return renderToStaticMarkup(
		<VisualSlot
			conversationId={id}
			conversation={conversation}
			library={emptyLibrary}
			rendered={withVisual ? { id: msgId, part: mapPart } : undefined}
			closing={closing}
			readOnly={false}
			replying={false}
			seesImages={false}
			onClose={noop}
			onProblem={noop}
			onRunCode={ok}
			onSendPad={ok}
		/>,
	);
};

describe("VisualSlot", () => {
	test("renders an empty slot when no visual is mounted", () => {
		expect(renderSlot(false, false)).toBe('<div class="visual-slot"></div>');
	});

	test("renders an interactive visual pane while open", () => {
		const out = renderSlot(false);
		expect(out).toContain('class="visual-slot"');
		expect(out).toContain('class="visual-pane"');
		expect(out).toContain("Where you stand");
		expect(out).not.toContain("data-closing");
		expect(out).not.toContain("inert");
	});

	test("marks a closing visual pane as closing and inert during exit", () => {
		const out = renderSlot(true);
		expect(out).toContain("data-closing=");
		expect(out).toContain('inert=""');
		expect(out).toContain("Where you stand");
	});
});
