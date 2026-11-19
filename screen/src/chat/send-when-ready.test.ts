import { afterEach, describe, expect, test } from "bun:test";
import { act } from "react";
import { cleanup, renderHook } from "../testing/render-hook.tsx";
import { useSendWhenReady } from "./send-when-ready.ts";

interface Props {
	readonly ready: boolean;
	readonly send: () => void;
}

const sendWhenReady = (props: Props) =>
	renderHook(({ ready, send }: Props) => useSendWhenReady(ready, send), props);

afterEach(cleanup);

describe("a send asked for before the engine is reachable", () => {
	test("goes out at once when the engine is there", async () => {
		const sent: string[] = [];
		const hook = await sendWhenReady({
			ready: true,
			send: () => sent.push("hi"),
		});
		await act(() => hook.result().ask());
		expect(sent).toEqual(["hi"]);
		expect(hook.result().waiting).toBe(false);
	});

	test("waits while the screen connects, then goes out once", async () => {
		const sent: string[] = [];
		const send = () => sent.push("hi");
		const hook = await sendWhenReady({ ready: false, send });
		await act(() => hook.result().ask());
		expect(sent).toEqual([]);
		expect(hook.result().waiting).toBe(true);

		await hook.rerender({ ready: true, send });
		expect(sent).toEqual(["hi"]);
		expect(hook.result().waiting).toBe(false);

		await hook.rerender({ ready: false, send });
		await hook.rerender({ ready: true, send });
		expect(sent).toEqual(["hi"]);
	});

	test("sends what the learner has typed by the time the engine is there", async () => {
		const sent: string[] = [];
		const hook = await sendWhenReady({
			ready: false,
			send: () => sent.push("Wha"),
		});
		await act(() => hook.result().ask());
		await hook.rerender({ ready: false, send: () => sent.push("What is it?") });
		await hook.rerender({ ready: true, send: () => sent.push("What is it?") });
		expect(sent).toEqual(["What is it?"]);
	});

	test("asked twice while waiting, it still goes out once", async () => {
		const sent: string[] = [];
		const send = () => sent.push("hi");
		const hook = await sendWhenReady({ ready: false, send });
		await act(() => hook.result().ask());
		await act(() => hook.result().ask());
		await hook.rerender({ ready: true, send });
		expect(sent).toEqual(["hi"]);
	});

	test("nothing goes out when the learner never asked", async () => {
		const sent: string[] = [];
		const send = () => sent.push("hi");
		const hook = await sendWhenReady({ ready: false, send });
		await hook.rerender({ ready: true, send });
		expect(sent).toEqual([]);
	});
});
