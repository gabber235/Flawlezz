import { describe, expect, test } from "bun:test";
import { createJuice, talkWaitMs, type JuiceSound } from "./juice.ts";
import { noop } from "../noop.ts";

function setup(saved?: string) {
	let now = 0;
	const played: JuiceSound[] = [];
	const store = new Map<string, string>(
		saved ? [["flawlezz.juice", saved]] : [],
	);
	const juice = createJuice({
		now: () => now,
		play: (sound) => played.push(sound),
		buzz: noop,
		storage: {
			getItem: (key) => store.get(key) ?? null,
			setItem: (key, value) => {
				store.set(key, value);
			},
		},
	});
	const wait = (ms: number) => {
		now += ms;
	};
	return { juice, played, store, wait };
}

describe("juice", () => {
	test("a sound plays at once while nobody talks", () => {
		const { juice, played } = setup();
		juice.fire("medium");
		expect(played).toEqual([{ size: "medium" }]);
	});

	test("a sound never plays while the learner talks: it waits until they stop", () => {
		const { juice, played, wait } = setup();
		juice.talking(true);
		juice.fire("small");
		juice.fire("medium", 2);
		juice.fire("small");
		expect(played).toEqual([]);
		wait(1000);
		juice.talking(false);
		// Only the biggest one waited.
		expect(played).toEqual([{ size: "medium", step: 2 }]);
	});

	test("a sound that waited too long for the talking to end is skipped", () => {
		const { juice, played, wait } = setup();
		juice.talking(true);
		juice.fire("big");
		wait(talkWaitMs + 1);
		juice.talking(false);
		juice.talking(true);
		juice.talking(false);
		expect(played).toEqual([]);
	});

	test("quiet shrinks every moment to small; sound off plays nothing; both are kept", () => {
		const { juice, played, store } = setup();
		juice.change({ juice: "quiet" });
		juice.fire("big");
		expect(played).toEqual([{ size: "small" }]);
		juice.change({ sound: false });
		juice.fire("medium");
		expect(played).toHaveLength(1);
		expect(setup(store.get("flawlezz.juice")).juice.settings()).toEqual({
			juice: "quiet",
			sound: false,
		});
	});

	test("unreadable settings fall back to full with sound", () => {
		expect(setup("{oops").juice.settings()).toEqual({
			juice: "full",
			sound: true,
		});
	});
});
