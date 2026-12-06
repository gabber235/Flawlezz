import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

const kitSource = readFileSync(new URL("./kit.js", import.meta.url), "utf8");

interface AnimationRecord {
	readonly keyframes: readonly Record<string, unknown>[];
	readonly options: Record<string, unknown> | undefined;
}

class FakeElement {
	readonly tagName: string;
	readonly attributes = new Map<string, string>();
	readonly children: FakeElement[] = [];
	readonly animations: AnimationRecord[] = [];
	readonly dataset: Record<string, string> = {};
	readonly style: Record<string, string> = {};
	readonly classList = {
		add: () => undefined,
		remove: () => undefined,
		toggle: () => undefined,
	};
	parent: FakeElement | null = null;
	textContent = "";
	className = "";
	hidden = false;
	disabled = false;
	type = "";
	value = "";
	clientWidth = 640;
	onclick: (() => void) | null = null;
	oninput: (() => void) | null = null;

	constructor(tagName: string) {
		this.tagName = tagName;
	}

	setAttribute(name: string, value: unknown): void {
		this.attributes.set(name, String(value));
	}

	getAttribute(name: string): string | null {
		return this.attributes.get(name) ?? null;
	}

	removeAttribute(name: string): void {
		this.attributes.delete(name);
	}

	appendChild(child: FakeElement): FakeElement {
		child.parent = this;
		this.children.push(child);
		return child;
	}

	replaceChildren(...nodes: FakeElement[]): void {
		for (const child of this.children) {
			child.parent = null;
		}
		this.children.length = 0;
		for (const node of nodes) {
			this.appendChild(node);
		}
	}

	remove(): void {
		if (!this.parent) {
			return;
		}
		const index = this.parent.children.indexOf(this);
		if (index >= 0) {
			this.parent.children.splice(index, 1);
		}
		this.parent = null;
	}

	animate(
		keyframes: readonly Record<string, unknown>[],
		options?: Record<string, unknown>,
	): { onfinish: (() => void) | null } {
		this.animations.push({ keyframes, options });
		return { onfinish: null };
	}

	addEventListener(): void {
		// No interactive pointer or keyboard events are dispatched in these unit tests.
	}

	querySelectorAll(selector: string): FakeElement[] {
		if (selector !== "[data-key]") {
			return [];
		}
		const found: FakeElement[] = [];
		const visit = (el: FakeElement) => {
			for (const child of el.children) {
				if ("key" in child.dataset) {
					found.push(child);
				}
				visit(child);
			}
		};
		visit(this);
		return found;
	}

	click(): void {
		this.onclick?.();
	}
}

interface KitSceneApi {
	fmt: (value: unknown, digits?: number) => string;
	scene: (config: Record<string, unknown>) => void;
}

const darkTheme = {
	bg: "#17162a",
	panel: "#211f38",
	ink: "#f4f1ff",
	soft: "#a9a5c7",
	line: "#34315a",
	primary: "#7b7bff",
	mint: "#1fbf94",
	coral: "#ff7a59",
	sun: "#ffc53d",
	grey: "#3d3a5e",
};

function findAll(
	root: FakeElement,
	match: (node: FakeElement) => boolean,
): FakeElement[] {
	const found: FakeElement[] = [];
	const visit = (node: FakeElement) => {
		for (const child of node.children) {
			if (match(child)) {
				found.push(child);
			}
			visit(child);
		}
	};
	visit(root);
	return found;
}

function findByKey(root: FakeElement, key: string): FakeElement {
	const match = root
		.querySelectorAll("[data-key]")
		.find((el) => el.dataset.key === key);
	if (!match) {
		throw new Error(`No SVG element found with data-key="${key}"`);
	}
	return match;
}

function findButton(root: FakeElement, label: string): FakeElement {
	const [match] = findAll(
		root,
		(node) => node.tagName === "button" && node.textContent === label,
	);
	if (!match) {
		throw new Error(`No button found with text "${label}"`);
	}
	return match;
}

function loadKit(reducedMotion = false) {
	const root = new FakeElement("div");
	let now = 0;
	let nextRafId = 1;
	let nextTimerId = 1;
	const pendingFrames = new Map<number, (time: number) => void>();
	const intervals = new Map<number, () => void>();

	const sandbox: Record<string, unknown> = {
		// biome-ignore lint/style/useNamingConvention: global name read by kit.js
		KIT_THEME: darkTheme,
		document: {
			getElementById: (id: string) => (id === "kit-root" ? root : null),
			createElement: (tag: string) => new FakeElement(tag),
			// biome-ignore lint/style/useNamingConvention: DOM method name called by kit.js
			createElementNS: (_ns: string, tag: string) => new FakeElement(tag),
		},
		matchMedia: () => ({ matches: reducedMotion }),
		addEventListener: () => undefined,
		requestAnimationFrame: (callback: (time: number) => void) => {
			const id = nextRafId++;
			pendingFrames.set(id, callback);
			return id;
		},
		cancelAnimationFrame: (id: number) => {
			pendingFrames.delete(id);
		},
		performance: { now: () => now },
		// biome-ignore lint/style/useNamingConvention: browser global constructed by kit.js
		ResizeObserver: function fakeResizeObserver() {
			return { observe: () => undefined };
		},
		setInterval: (callback: () => void) => {
			const id = nextTimerId++;
			intervals.set(id, callback);
			return id;
		},
		clearInterval: (id: number) => {
			intervals.delete(id);
		},
		structuredClone,
	};
	sandbox.globalThis = sandbox;
	runInNewContext(kitSource, sandbox);

	const barButtons = () => {
		const [bar] = findAll(root, (node) => node.className === "kit-bar");
		if (!bar) {
			throw new Error("No step bar rendered");
		}
		const [back, play, next, counter] = bar.children;
		if (!(back && play && next && counter)) {
			throw new Error("Incomplete step bar");
		}
		return { back, play, next, counter };
	};

	return {
		kit: sandbox.Kit as KitSceneApi,
		byKey: (key: string) => findByKey(root, key),
		button: (label: string) => findButton(root, label),
		barButtons,
		segments: () => findAll(root, (node) => node.className === "kit-segment"),
		caption: () => {
			const [node] = findAll(root, (el) => el.className === "kit-caption");
			return node?.textContent ?? "";
		},
		intervals,
		tick: () => {
			for (const callback of [...intervals.values()]) {
				callback();
			}
		},
		flushFrames: (advanceMs: number) => {
			now += advanceMs;
			const callbacks = [...pendingFrames.values()];
			pendingFrames.clear();
			for (const callback of callbacks) {
				callback(now);
			}
		},
	};
}

describe("kit.js", () => {
	test("newly entering d.node animates without overriding its (x, y) SVG transform", () => {
		const { kit, byKey } = loadKit(false);
		kit.scene({
			size: [640, 320],
			draw(d: { node: (key: string, props: Record<string, unknown>) => void }) {
				d.node("box", { x: 180, y: 120, text: "Node A" });
			},
		});

		const outer = byKey("box");
		expect(outer.tagName).toBe("g");
		expect(outer.getAttribute("transform")).toBe("translate(180 120)");

		// Animating CSS `transform` directly on the positioned outer <g> overrides the SVG
		// `transform="translate(x y)"` attribute and flashes the node at (0, 0) for 380ms.
		const outerAnimatesTransform = outer.animations.some((record) =>
			record.keyframes.some((frame) => "transform" in frame),
		);
		expect(outerAnimatesTransform).toBe(false);

		const inner = outer.children.find((child) => child.tagName === "g");
		expect(inner).toBeDefined();
		expect(inner?.children.map((child) => child.tagName)).toEqual([
			"rect",
			"text",
		]);
		expect(inner?.children[1]?.textContent).toBe("Node A");
		expect(inner?.animations).toEqual([
			{
				keyframes: [
					// biome-ignore lint/security/noSecrets: an animation keyframe, not a secret
					{ opacity: 0, transform: "translateY(6px)" },
					{ opacity: 1, transform: "none" },
				],
				options: { duration: 380, easing: "ease-out" },
			},
		]);
	});

	test("d.node keeps its inner wrapper when moving and pulsing on a later step", () => {
		const { kit, byKey, button, flushFrames } = loadKit(false);
		kit.scene({
			size: [640, 320],
			init: () => ({ x: 100, y: 80, label: "Start", changed: false }),
			step: (state: {
				x: number;
				y: number;
				label: string;
				changed: boolean;
			}) => {
				if (state.label === "Moved") {
					return null;
				}
				state.x = 300;
				state.y = 160;
				state.label = "Moved";
				state.changed = true;
				return { caption: "Step 1" };
			},
			draw(
				d: { node: (key: string, props: Record<string, unknown>) => void },
				state: { x: number; y: number; label: string; changed: boolean },
			) {
				d.node("box", {
					x: state.x,
					y: state.y,
					text: state.label,
					changed: state.changed,
				});
			},
		});

		const outer = byKey("box");
		const inner = outer.children.find((child) => child.tagName === "g");
		expect(inner).toBeDefined();
		expect(inner?.animations).toHaveLength(1);

		button("Next").click();
		// Redrawing an existing node must reuse its inner wrapper instead of replaying entrance.
		expect(outer.children.find((child) => child.tagName === "g")).toBe(inner);
		expect(inner?.animations).toHaveLength(1);

		const rect = inner?.children.find((child) => child.tagName === "rect");
		const text = inner?.children.find((child) => child.tagName === "text");
		expect(text?.textContent).toBe("Moved");
		expect(rect?.animations).toEqual([
			{
				keyframes: [
					{ transform: "scale(1)" },
					{ transform: "scale(1.12)" },
					{ transform: "scale(1)" },
				],
				options: { duration: 420, easing: "ease-out" },
			},
		]);

		flushFrames(600);
		expect(outer.getAttribute("transform")).toBe("translate(300 160)");
	});

	test("focus dimming keeps non focused elements readable at 0.5 opacity", () => {
		const { kit, byKey } = loadKit(true);
		kit.scene({
			size: [640, 320],
			start: { focus: ["hero"] },
			draw(d: {
				circle: (key: string, props: Record<string, unknown>) => void;
				text: (key: string, props: Record<string, unknown>) => void;
				line: (key: string, props: Record<string, unknown>) => void;
			}) {
				d.circle("hero", { x: 200, y: 120, r: 24 });
				d.text("hero:label", { x: 200, y: 120, text: "Focus" });
				d.line("axis", { from: [40, 260], to: [600, 260] });
				d.line("grid", { from: [40, 200], to: [600, 200], opacity: 0.6 });
			},
		});

		expect(byKey("hero").style.opacity).toBe("1");
		expect(byKey("hero:label").style.opacity).toBe("1");
		expect(byKey("axis").style.opacity).toBe("0.5");
		expect(byKey("grid").style.opacity).toBe("0.3");
	});
});

describe("Kit stepping bar", () => {
	test("disables Next and flips Play to Replay immediately on the final step", () => {
		const { kit, barButtons, caption } = loadKit(true);
		kit.scene({
			init: () => ({ step: 0 }),
			start: { caption: "Start caption" },
			step(state: { step: number }, _p: unknown, i: number) {
				if (i > 2) {
					return null;
				}
				state.step = i;
				return { caption: `Step ${i} caption` };
			},
			draw() {
				// Drawing is not under test here.
			},
		});

		const { back, play, next, counter } = barButtons();
		expect(back.disabled).toBe(true);
		expect(next.disabled).toBe(false);
		expect(play.textContent).toBe("Play");
		expect(counter.textContent).toBe("Start");

		next.click();
		expect(back.disabled).toBe(false);
		expect(next.disabled).toBe(false);
		expect(play.textContent).toBe("Play");
		expect(counter.textContent).toBe("Step 1");
		expect(caption()).toBe("Step 1 caption");

		next.click();
		expect(back.disabled).toBe(false);
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");
		expect(counter.textContent).toBe("Step 2");
		expect(caption()).toBe("Step 2 caption");
	});

	test("stops auto playback on the final step without an extra idle tick", () => {
		const { kit, barButtons, intervals, tick } = loadKit(true);
		kit.scene({
			init: () => ({ step: 0 }),
			step(state: { step: number }, _p: unknown, i: number) {
				if (i > 2) {
					return null;
				}
				state.step = i;
				return { caption: `Step ${i}` };
			},
			draw() {
				// Drawing is not under test here.
			},
		});

		const { play, next, counter } = barButtons();
		play.click();
		expect(play.textContent).toBe("Pause");
		expect(intervals.size).toBe(1);

		tick();
		expect(counter.textContent).toBe("Step 1");
		expect(play.textContent).toBe("Pause");
		expect(intervals.size).toBe(1);

		tick();
		expect(counter.textContent).toBe("Step 2");
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");
		expect(intervals.size).toBe(0);

		play.click();
		expect(counter.textContent).toBe("Start");
		expect(play.textContent).toBe("Pause");
		expect(intervals.size).toBe(1);

		play.click();
		expect(play.textContent).toBe("Play");
		expect(intervals.size).toBe(0);
	});

	test("recomputes Next and Replay state cleanly when a parameter changes", () => {
		const { kit, barButtons, button, intervals } = loadKit(true);
		kit.scene({
			params: {
				limit: { label: "Steps", options: [1, 2], value: 1 },
			},
			init: () => ({ step: 0 }),
			step(state: { step: number }, p: { limit: number }, i: number) {
				if (i > p.limit) {
					return null;
				}
				state.step = i;
				return { caption: `Step ${i}` };
			},
			draw() {
				// Drawing is not under test here.
			},
		});

		const { back, play, next, counter } = barButtons();
		next.click();
		expect(counter.textContent).toBe("Step 1");
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");

		button("2").click();
		expect(next.disabled).toBe(false);
		expect(play.textContent).toBe("Play");

		next.click();
		expect(counter.textContent).toBe("Step 2");
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");

		back.click();
		expect(counter.textContent).toBe("Step 1");
		expect(next.disabled).toBe(false);

		play.click();
		expect(play.textContent).toBe("Pause");
		expect(intervals.size).toBe(1);

		button("1").click();
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");
		expect(intervals.size).toBe(0);
	});

	test("disables Play and Next at Start when a stepped scene has zero steps", () => {
		const { kit, barButtons } = loadKit(true);
		kit.scene({
			step: () => null,
			draw() {
				// Drawing is not under test here.
			},
		});

		const { back, play, next } = barButtons();
		expect(back.disabled).toBe(true);
		expect(next.disabled).toBe(true);
		expect(play.disabled).toBe(true);
		expect(play.textContent).toBe("Play");
	});

	test("disables Next and flips Play to Replay when maxSteps is reached", () => {
		const { kit, barButtons } = loadKit(true);
		kit.scene({
			maxSteps: 2,
			init: () => ({ step: 0 }),
			step(state: { step: number }, _p: unknown, i: number) {
				state.step = i;
				return { caption: `Step ${i}` };
			},
			draw() {
				// Drawing is not under test here.
			},
		});

		const { play, next, counter } = barButtons();
		next.click();
		expect(next.disabled).toBe(false);
		next.click();
		expect(counter.textContent).toBe("Step 2");
		expect(next.disabled).toBe(true);
		expect(play.textContent).toBe("Replay");

		play.click();
		expect(counter.textContent).toBe("Start");
		expect(play.textContent).toBe("Pause");
	});
});

describe("Kit parameter options and fmt", () => {
	test("renders string option labels directly instead of NaN", () => {
		const { kit, segments } = loadKit(true);
		const drawn: string[] = [];
		kit.scene({
			params: {
				side: {
					label: "Side",
					options: ["left", "center", "right"],
					value: "left",
				},
			},
			draw(_d: unknown, _s: unknown, ctx: { p: { side: string } }) {
				drawn.push(ctx.p.side);
			},
		});

		const buttons = segments();
		expect(buttons.map((b) => b.textContent)).toEqual([
			"left",
			"center",
			"right",
		]);
		expect(buttons.map((b) => b.getAttribute("aria-pressed"))).toEqual([
			"true",
			"false",
			"false",
		]);

		buttons[2]?.click();
		expect(buttons.map((b) => b.getAttribute("aria-pressed"))).toEqual([
			"false",
			"false",
			"true",
		]);
		expect(drawn).toEqual(["left", "right"]);
	});

	test("formats numeric options with unit while leaving string options plain", () => {
		const { kit, segments } = loadKit(true);
		kit.scene({
			params: {
				delay: {
					label: "Delay",
					options: [1, 2.5, "auto"],
					value: 1,
					unit: "s",
				},
			},
			draw() {
				// Drawing is not under test here.
			},
		});

		expect(segments().map((b) => b.textContent)).toEqual([
			"1 s",
			"2.5 s",
			"auto",
		]);
	});

	test("fmt formats numbers and returns non numeric values as strings", () => {
		const { kit } = loadKit(true);
		expect(kit.fmt(3)).toBe("3");
		expect(kit.fmt(3.5)).toBe("3.5");
		expect(kit.fmt(4.567)).toBe("4.57");
		expect(kit.fmt("left")).toBe("left");
		expect(kit.fmt("")).toBe("");
		expect(kit.fmt(null)).toBe("null");
		expect(kit.fmt(Number.NaN)).toBe("NaN");
		expect(kit.fmt(Number.POSITIVE_INFINITY)).toBe("Infinity");
	});
});
