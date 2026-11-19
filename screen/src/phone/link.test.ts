import { afterEach, describe, expect, test } from "bun:test";
import { fakeTauri, flush } from "../testing/tauri.ts";
import * as plain from "./link.ts";

type Link = typeof import("./link.ts");

let shell: ReturnType<typeof fakeTauri> | undefined;
const savedLocation = Object.getOwnPropertyDescriptor(globalThis, "location");
let copies = 0;

/** A fresh copy of the module as it loads in the app, at an address with `search`. */
async function inApp(
	search: string,
	answer: (command: string, args: unknown) => unknown = () => null,
): Promise<{ link: Link; tauri: ReturnType<typeof fakeTauri> }> {
	shell = fakeTauri(answer);
	Object.defineProperty(globalThis, "location", {
		value: { search },
		configurable: true,
		writable: true,
	});
	const fresh = `./link.ts?copy=${copies++}`;
	return { link: (await import(fresh)) as Link, tauri: shell };
}

afterEach(() => {
	shell?.restore();
	shell = undefined;
	if (savedLocation) {
		Object.defineProperty(globalThis, "location", savedLocation);
	} else {
		delete (globalThis as { location?: unknown }).location;
	}
});

describe("outside the app", () => {
	test("this is a Mac screen with no phone link and no phones", () => {
		expect(plain.device).toBe("mac");
		expect(plain.phoneLink).toBeUndefined();
		expect(plain.macPhones).toBeUndefined();
	});

	test("a failed shell call reads as its message or its plain text", () => {
		expect(plain.linkProblem(new Error("The code expired."))).toBe(
			"The code expired.",
		);
		expect(plain.linkProblem("refused")).toBe("refused");
	});
});

describe("the phone's link in the app", () => {
	test("asks the shell for each thing by its command", async () => {
		const { link, tauri } = await inApp("?device=phone", (command) =>
			command === "link_pair"
				? { state: "refused", reason: "The code expired." }
				: { state: "unpaired" },
		);
		expect(link.device).toBe("phone");
		expect(link.macPhones).toBeUndefined();
		const phone = link.phoneLink;
		expect(await phone?.state()).toEqual({ state: "unpaired" });
		expect(await phone?.pair("ABC-123")).toEqual({
			state: "refused",
			reason: "The code expired.",
		});
		await phone?.retry();
		await phone?.forget();
		expect(tauri.commands).toEqual([
			{ command: "link_state", args: {} },
			{ command: "link_pair", args: { code: "ABC-123" } },
			{ command: "link_retry", args: {} },
			{ command: "link_forget", args: {} },
		]);
	});

	test("follows the link's state until told to stop", async () => {
		const { link, tauri } = await inApp("?device=phone");
		const seen: unknown[] = [];
		const stop = link.phoneLink?.listen((state) => seen.push(state));
		await flush();
		tauri.emit("link-state", { state: "connecting", mac: "Studio" });
		stop?.();
		await flush();
		tauri.emit("link-state", { state: "away", mac: "Studio" });
		expect(seen).toEqual([{ state: "connecting", mac: "Studio" }]);
		expect(tauri.listeners("link-state")).toBe(0);
	});

	test("stopping before the shell confirmed the listener still removes it", async () => {
		const { link, tauri } = await inApp("?device=phone");
		tauri.holdListens();
		const seen: unknown[] = [];
		const stop = link.phoneLink?.listen((state) => seen.push(state));
		stop?.();
		tauri.releaseListens();
		await flush();
		expect(tauri.listeners("link-state")).toBe(0);
		tauri.emit("link-state", { state: "unpaired" });
		expect(seen).toEqual([]);
	});

	describe("scanning a pairing code", () => {
		const camera =
			(check: string, request: string, scanned: () => unknown) =>
			(command: string) => {
				switch (command) {
					case "plugin:barcode-scanner|check_permissions":
						return { camera: check };
					case "plugin:barcode-scanner|request_permissions":
						return { camera: request };
					case "plugin:barcode-scanner|scan":
						return scanned();
					default:
						return null;
				}
			};

		test("reads the code once the camera is allowed", async () => {
			const { link, tauri } = await inApp(
				"?device=phone",
				camera("granted", "denied", () => ({ content: "PAIR-1" })),
			);
			expect(await link.phoneLink?.scan?.()).toBe("PAIR-1");
			expect(tauri.commands.map((call) => call.command)).not.toContain(
				"plugin:barcode-scanner|request_permissions",
			);
		});

		test("asks for the camera the first time", async () => {
			const { link } = await inApp(
				"?device=phone",
				camera("prompt", "granted", () => ({ content: "PAIR-2" })),
			);
			expect(await link.phoneLink?.scan?.()).toBe("PAIR-2");
		});

		test("explains how to go on when the camera is refused", async () => {
			const { link, tauri } = await inApp(
				"?device=phone",
				camera("denied", "denied", () => ({ content: "never" })),
			);
			await expect(link.phoneLink?.scan?.()).rejects.toThrow(
				"Flawlezz may not use the camera. Allow it in Settings, or paste the code instead.",
			);
			expect(tauri.commands.map((call) => call.command)).not.toContain(
				"plugin:barcode-scanner|scan",
			);
		});

		test("backing out of the scan is no code, not a failure", async () => {
			const { link } = await inApp(
				"?device=phone",
				camera("granted", "granted", () => {
					throw new Error("cancelled");
				}),
			);
			expect(await link.phoneLink?.scan?.()).toBeUndefined();
		});
	});
});

describe("the Mac's phones in the app", () => {
	test("asks the shell for codes and phones, and follows the list", async () => {
		const offer = { code: "C0DE", svg: "<svg/>", expiresInSeconds: 300 };
		const { link, tauri } = await inApp("", (command) =>
			command === "phone_offer" ? offer : [],
		);
		expect(link.device).toBe("mac");
		expect(link.phoneLink).toBeUndefined();
		const phones = link.macPhones;
		expect(await phones?.offer()).toEqual(offer);
		expect(await phones?.phones()).toEqual([]);
		await phones?.forget("phone-1");
		expect(tauri.commands).toEqual([
			{ command: "phone_offer", args: {} },
			{ command: "phones", args: {} },
			{ command: "phone_forget", args: { id: "phone-1" } },
		]);

		const lists: unknown[] = [];
		const stop = phones?.listen((list) => lists.push(list));
		await flush();
		tauri.emit("phones", [{ id: "phone-1", connected: true }]);
		stop?.();
		await flush();
		expect(lists).toEqual([[{ id: "phone-1", connected: true }]]);
		expect(tauri.listeners("phones")).toBe(0);
	});
});
