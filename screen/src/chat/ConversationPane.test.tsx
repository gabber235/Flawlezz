// biome-ignore-all lint/style/useFilenamingConvention: the test is named after ConversationPane.tsx, the module it tests
import { describe, expect, test } from "bun:test";
import { conversationId, emptyLibrary } from "@flawlezz/protocol";
import { renderToStaticMarkup } from "react-dom/server";
import type { EngineClient } from "../engine/client.ts";
import { ConversationPane } from "./ConversationPane.tsx";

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
	});

	test("an earlier chat is for reading only, without a composer", () => {
		expect(pane(true)).not.toContain("composer");
	});
});
