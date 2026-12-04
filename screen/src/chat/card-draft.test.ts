import { afterEach, beforeEach, describe, expect, jest, test } from "bun:test";
import type { AnswerDraft } from "@flawlezz/protocol";
import { act } from "react";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import {
	draftPause,
	lockedBy,
	shownDraft,
	useTypedDraft,
} from "./card-draft.ts";

const pass = (ms: number) => act(() => jest.advanceTimersByTime(ms));

/** The card's draft as the engine keeps it, and every text the card asked it to save. */
async function card(saved: AnswerDraft | undefined) {
	const sent: string[] = [];
	const hook = await renderHook(
		(draft: AnswerDraft | undefined) =>
			useTypedDraft(draft, (text) => sent.push(text)),
		saved,
	);
	const shown = () => {
		const { typed, unsure } = hook.result();
		return shownDraft(undefined, typed, unsure);
	};
	const type = (text: string) => act(() => hook.result().type(text));
	return { hook, sent, shown, type };
}

beforeEach(() => {
	jest.useFakeTimers();
});

afterEach(async () => {
	await cleanup();
	jest.useRealTimers();
});

describe("a question card's draft", () => {
	test("an I don't know kept when the learner stops talking marks the card, and Lock in locks it", async () => {
		const { hook, shown } = await card(undefined);
		expect(lockedBy(shown())).toBeUndefined();

		await hook.rerender({ dontKnow: true });
		expect(shown()).toEqual({ text: "", dontKnow: true });
		expect(lockedBy(shown())).toEqual({ text: "", dontKnow: true });
	});

	test("typing replaces a kept I don't know and is saved once the learner pauses", async () => {
		const { sent, shown, type } = await card({ dontKnow: true });
		await type("4");
		expect(shown()).toEqual({ text: "4", dontKnow: false });
		expect(lockedBy(shown())).toEqual({ text: "4" });

		await pass(draftPause - 1);
		expect(sent).toEqual([]);
		await type("42");
		await pass(draftPause);
		expect(sent).toEqual(["42"]);
	});

	test("the engine echoing typing back leaves the box as typed", async () => {
		const { hook, shown, type } = await card({ text: "" });
		await type("42");
		await pass(draftPause);
		// The learner types on while the save of "42" travels; its echo must not undo that.
		await type("42 ");
		await hook.rerender({ text: "42" });
		expect(shown().text).toBe("42 ");
	});

	test("what is heard while the learner talks wins over what was typed or kept", () => {
		const heard = { ask: "q1", draft: "7" };
		expect(shownDraft(heard, "4", true)).toEqual({
			text: "7",
			dontKnow: false,
		});
		expect(shownDraft({ ask: "q1", dontKnow: true }, "4", false)).toEqual({
			text: "",
			dontKnow: true,
		});
		// Nothing heard yet: the box keeps what was there.
		expect(shownDraft({ ask: "q1" }, "4", false)).toEqual({
			text: "4",
			dontKnow: false,
		});
	});

	test("Lock in locks the trimmed text and nothing while the box is blank", () => {
		expect(lockedBy({ text: "  12 ", dontKnow: false })).toEqual({
			text: "12",
		});
		expect(lockedBy({ text: "   ", dontKnow: false })).toBeUndefined();
	});
});
