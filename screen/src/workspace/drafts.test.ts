import { afterEach, describe, expect, test } from "bun:test";
import { readDraft, saveDraft } from "./drafts.ts";

interface Draft {
	readonly text: string;
}
const isDraft = (saved: unknown): saved is Draft =>
	typeof saved === "object" &&
	saved !== null &&
	typeof (saved as Draft).text === "string";

const pageStorage = Object.getOwnPropertyDescriptor(globalThis, "localStorage");

/** Storage as a page has it, or storage that throws on every use, as when it is blocked or full. */
function storage(kind: "working" | "blocked" | "full") {
	const items = new Map<string, string>();
	const refuse = (what: string) => () => {
		throw new DOMException(what, "SecurityError");
	};
	const value: Pick<Storage, "getItem" | "setItem"> = {
		getItem:
			kind === "blocked" ? refuse("blocked") : (key) => items.get(key) ?? null,
		setItem:
			kind === "working"
				? (key, text) => {
						items.set(key, text);
					}
				: refuse("QuotaExceededError"),
	};
	Object.defineProperty(globalThis, "localStorage", {
		value,
		configurable: true,
	});
	return items;
}

afterEach(() => {
	if (pageStorage) {
		Object.defineProperty(globalThis, "localStorage", pageStorage);
	} else {
		delete (globalThis as { localStorage?: unknown }).localStorage;
	}
});

describe("drafts", () => {
	test("a saved draft reads back", () => {
		storage("working");
		saveDraft("pad:main", { text: "x = 2" });
		expect(readDraft("pad:main", isDraft)).toEqual({ text: "x = 2" });
	});

	test("nothing saved is no draft", () => {
		storage("working");
		expect(readDraft("pad:main", isDraft)).toBeUndefined();
	});

	test("a cleared draft is no draft", () => {
		storage("working");
		saveDraft("pad:main", { text: "x" });
		saveDraft("pad:main", null);
		expect(readDraft("pad:main", isDraft)).toBeUndefined();
	});

	test("a draft of another shape, or broken text, is no draft", () => {
		const items = storage("working");
		items.set("a", JSON.stringify({ text: 3 }));
		items.set("b", "{ not json");
		items.set("c", JSON.stringify(["x"]));
		for (const key of ["a", "b", "c"]) {
			expect(readDraft(key, isDraft)).toBeUndefined();
		}
	});

	test("blocked storage keeps the draft in the pane only, without failing", () => {
		storage("blocked");
		expect(() => saveDraft("pad:main", { text: "x" })).not.toThrow();
		expect(readDraft("pad:main", isDraft)).toBeUndefined();
	});

	test("full storage does not fail a save", () => {
		storage("full");
		expect(() => saveDraft("pad:main", { text: "x" })).not.toThrow();
	});

	test("missing storage is no draft and no failure", () => {
		delete (globalThis as { localStorage?: unknown }).localStorage;
		expect(() => saveDraft("pad:main", { text: "x" })).not.toThrow();
		expect(readDraft("pad:main", isDraft)).toBeUndefined();
	});

	test("a draft that cannot be written as text is not saved, without failing", () => {
		const items = storage("working");
		const loop: { self?: unknown } = {};
		loop.self = loop;
		expect(() => saveDraft("pad:main", loop)).not.toThrow();
		expect(items.size).toBe(0);
	});
});
