import type {
	LinkState,
	MacPhones,
	PairedPhone,
	PhoneLink,
	PhoneOffer,
} from "./link.ts";

/** Something that looks like a QR code: three finder squares and a seeded scatter. */
function demoQr(): string {
	const size = 29;
	const cells: string[] = [];
	let seed = 7;
	const random = () => {
		seed = (seed * 16_807) % 2_147_483_647;
		return seed / 2_147_483_647;
	};
	for (let y = 0; y < size; y++) {
		for (let x = 0; x < size; x++) {
			const dark = inFinder(x, y, size)
				? finderDark(x, y, size)
				: random() > 0.52;
			if (dark) {
				cells.push(`M${x} ${y}h1v1h-1z`);
			}
		}
	}
	return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size} ${size}"><path fill="currentColor" d="${cells.join("")}"/></svg>`;
}

/** Whether a cell lies in one of the three 7 by 7 finder squares, at every corner but the bottom right. */
function inFinder(x: number, y: number, size: number): boolean {
	const topLeft = (cx: number, cy: number) => cx < 7 && cy < 7;
	return topLeft(x, y) || topLeft(size - 1 - x, y) || topLeft(x, size - 1 - y);
}

/** A finder square is dark on its outer ring and in its 3 by 3 centre. */
function finderDark(x: number, y: number, size: number): boolean {
	const lx = x < 7 ? x : size - 1 - x;
	const ly = y < 7 ? y : size - 1 - y;
	return (
		lx === 0 ||
		lx === 6 ||
		ly === 0 ||
		ly === 6 ||
		(lx >= 2 && lx <= 4 && ly >= 2 && ly <= 4)
	);
}

/**
 * Stand ins for the phone link, for developing and recording in a browser. Only `link.ts`
 * picks them, in development builds. The phone's pairs with any code and then uses the engine
 * named in `?engine=&token=`; `&start=away` starts paired with the Mac asleep, and
 * `window.flawlezzLink("away")` and the like set its state by hand.
 */
export function demoLink(): PhoneLink {
	const params = new URLSearchParams(location.search);
	const listeners = new Set<(state: LinkState) => void>();
	// `&start=away` begins as a paired phone whose Mac is asleep.
	let state: LinkState =
		params.get("start") === "away"
			? { state: "away", mac: "MacBook Pro" }
			: { state: "unpaired" };
	const set = (next: LinkState) => {
		state = next;
		for (const listener of listeners) {
			listener(next);
		}
	};
	const connected = (): Extract<LinkState, { state: "connected" }> => ({
		state: "connected",
		mac: "MacBook Pro",
		url: params.get("engine") ?? "",
		token: params.get("token") ?? "",
		slow: false,
	});
	const byName: Record<string, () => LinkState> = {
		away: () => ({ state: "away", mac: "MacBook Pro" }),
		slow: () => ({ ...connected(), slow: true }),
		unpaired: () => ({ state: "unpaired" }),
	};
	Object.assign(globalThis, {
		flawlezzLink: (name: string) => set((byName[name] ?? connected)()),
	});

	return {
		state: async () => state,
		async pair(code) {
			set({ state: "pairing" });
			await new Promise((resolve) => setTimeout(resolve, 1400));
			set(
				code.startsWith("flawlezz://pair?")
					? connected()
					: {
							state: "refused",
							reason: "That is not a Flawlezz pairing code.",
						},
			);
			return state;
		},
		forget: async () => set({ state: "unpaired" }),
		retry: () => Promise.resolve(),
		listen(onState) {
			listeners.add(onState);
			return () => listeners.delete(onState);
		},
	};
}

/** The Mac's side: a code that "pairs" a phone a few seconds after it is shown. */
export function demoPhones(): MacPhones {
	const listeners = new Set<(phones: PairedPhone[]) => void>();
	let phones: PairedPhone[] = [];
	let pairing: ReturnType<typeof setTimeout> | undefined;
	const set = (next: PairedPhone[]) => {
		phones = next;
		for (const listener of listeners) {
			listener(next);
		}
	};

	return {
		offer(): Promise<PhoneOffer> {
			clearTimeout(pairing);
			pairing = setTimeout(
				() =>
					set([
						...phones,
						{
							id: `demo-${phones.length}`,
							name: "iPhone",
							pairedAt: Date.now() / 1000,
							connected: true,
						},
					]),
				6000,
			);
			return Promise.resolve({
				// biome-ignore lint/security/noSecrets: the stand in pairing link of the demo, not a secret
				code: "flawlezz://pair?id=demo&secret=demo&name=MacBook%20Pro&addrs=",
				svg: demoQr(),
				expiresInSeconds: 600,
			});
		},
		phones: async () => phones,
		forget: async (id) => set(phones.filter((phone) => phone.id !== id)),
		listen(onPhones) {
			listeners.add(onPhones);
			return () => listeners.delete(onPhones);
		},
	};
}
