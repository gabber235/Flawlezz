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
	const queue: FakeElement[] = [root];
	while (queue.length > 0) {
		const current = queue.shift();
		if (!current) {
			break;
		}
		if (current.tagName === "button" && current.textContent === label) {
			return current;
		}
		queue.push(...current.children);
	}
	throw new Error(`No button found with text "${label}"`);
}

function loadKit(reducedMotion = false) {
	const root = new FakeElement("div");
	let now = 0;
	let nextRafId = 1;
	const pendingFrames = new Map<number, (time: number) => void>();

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
		setInterval: () => 0,
		clearInterval: () => undefined,
	};
	sandbox.globalThis = sandbox;
	runInNewContext(kitSource, sandbox);

	return {
		kit: sandbox.Kit as KitSceneApi,
		byKey: (key: string) => findByKey(root, key),
		button: (label: string) => findButton(root, label),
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
