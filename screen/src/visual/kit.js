// The visual kit: runs inside the sandboxed frame, before the tutor's scene.
// The kit owns what every teaching visual must get right (stepping, captions, controls,
// smooth keyed motion, theme, reduced motion); the scene owns what the picture shows.
(() => {
	// biome-ignore lint/suspicious/noRedundantUseStrict: the frame loads the kit as a classic script, not a module, so this line is what makes it strict
	"use strict";
	const Ns = "http://www.w3.org/2000/svg";
	const theme = globalThis.KIT_THEME || {};
	const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
	const palette = {
		primary: theme.primary,
		mint: theme.mint,
		coral: theme.coral,
		sun: theme.sun,
		ink: theme.ink,
		soft: theme.soft,
		line: theme.line,
		panel: theme.panel,
		bg: theme.bg,
		grey: theme.grey,
	};
	const paint = (value) => (value in palette ? palette[value] : value);
	const glide = reduced ? 0 : 520;

	const el = (tag, attrs, parent) => {
		const node = document.createElementNS(Ns, tag);
		for (const [key, value] of Object.entries(attrs ?? {})) {
			node.setAttribute(key, value);
		}
		if (parent) {
			parent.appendChild(node);
		}
		return node;
	};
	const html = (tag, className, parent, text) => {
		const node = document.createElement(tag);
		if (className) {
			node.className = className;
		}
		if (text !== undefined) {
			node.textContent = text;
		}
		if (parent) {
			parent.appendChild(node);
		}
		return node;
	};
	const fmt = (n, digits = 2) =>
		Number.isInteger(n)
			? String(n)
			: Number(n)
					.toFixed(digits)
					// biome-ignore lint/performance/useTopLevelRegex: the kit runs as a classic script, so a regex outside this closure would be a global the tutor's scene could collide with
					.replace(/\.?0+$/, "");
	const ease = (t) => 1 - (1 - t) ** 3;

	/**
	 * A drawing pass: each call names an element by key. The same key next frame is the same
	 * element, which glides to its new numbers instead of blinking.
	 */
	function makeDrawer() {
		const specs = new Map();
		const add = (key, kind, props) => {
			if (specs.has(key)) {
				throw new Error(`Two elements share the key "${key}"`);
			}
			specs.set(key, { kind, props });
		};
		return {
			specs,
			api: {
				rect: (key, p) => add(key, "rect", p),
				circle: (key, p) => add(key, "circle", p),
				line: (key, p) => add(key, "line", p),
				arrow: (key, p) => add(key, "line", { ...p, arrow: true }),
				path: (key, p) => add(key, "path", p),
				text: (key, p) => add(key, "text", p),
				/** A box with a label in it, which grows to fit the label. */
				node: (key, p) => add(key, "node", p),
				/** Bars from a list of values: {x, y, w, h, values, max, colors?, labels?}. */
				bars: (key, p) => {
					const max = p.max ?? Math.max(...p.values, 1);
					// Many bars sit close together, so a histogram still reads as one shape.
					const gap = p.gap ?? Math.min(6, (p.w / p.values.length) * 0.18);
					const width = (p.w - gap * (p.values.length - 1)) / p.values.length;
					p.values.forEach((value, index) => {
						const height = (Math.max(0, value) / max) * p.h;
						const color = Array.isArray(p.colors) ? p.colors[index] : p.color;
						add(`${key}:${index}`, "rect", {
							x: p.x + index * (width + gap),
							y: p.y + p.h - height,
							w: width,
							h: height,
							r: 3,
							fill: color ?? "primary",
						});
						if (p.labels) {
							add(`${key}:label:${index}`, "text", {
								x: p.x + index * (width + gap) + width / 2,
								y: p.y + p.h + 16,
								text: String(p.labels[index]),
								size: 12,
								anchor: "middle",
								fill: "soft",
							});
						}
					});
				},
			},
		};
	}

	/** Numbers each element kind tweens, and how they become attributes. */
	const numeric = {
		rect: ["x", "y", "w", "h", "r", "opacity"],
		circle: ["x", "y", "r", "opacity"],
		line: ["x1", "y1", "x2", "y2", "opacity"],
		path: ["opacity"],
		text: ["x", "y", "opacity"],
		node: ["x", "y", "opacity"],
	};

	function normalise(kind, props) {
		const p = { opacity: 1, ...props };
		if (kind === "line") {
			const [x1, y1] = p.from || [0, 0];
			const [x2, y2] = p.to || [0, 0];
			Object.assign(p, { x1, y1, x2, y2 });
		}
		return p;
	}

	function applyStyle(node, kind, p, dim) {
		node.style.opacity = String((p.opacity ?? 1) * (dim ? 0.22 : 1));
		if (kind === "text") {
			styleText(node, p);
		} else {
			styleShape(node, kind, p);
		}
	}

	function styleText(node, p) {
		node.setAttribute("fill", paint(p.fill ?? "ink"));
		node.setAttribute("font-size", p.size ?? 14);
		node.setAttribute("font-weight", p.weight ?? 500);
		node.setAttribute("text-anchor", p.anchor ?? "start");
		node.setAttribute("dominant-baseline", "middle");
		node.textContent = p.text ?? "";
	}

	function styleShape(node, kind, p) {
		const look = shapeLook(kind, p);
		node.setAttribute("fill", look.fill);
		node.setAttribute("stroke", look.stroke);
		node.setAttribute("stroke-width", look.strokeWidth);
		node.setAttribute("stroke-linecap", "round");
		node.setAttribute("stroke-linejoin", "round");
		if (p.dashed) {
			node.setAttribute("stroke-dasharray", "6 6");
		} else {
			node.removeAttribute("stroke-dasharray");
		}
		if (kind === "line" && p.arrow) {
			node.setAttribute(
				"marker-end",
				`url(#arrow-${markerFor(p.stroke ?? "ink")})`,
			);
		}
		if (kind === "path") {
			node.setAttribute("d", p.d ?? "");
		}
	}

	/** Lines and paths are strokes by default; other shapes are filled. A line is never filled. */
	function shapeLook(kind, p) {
		if (kind === "line") {
			return {
				fill: "none",
				stroke: paint(p.stroke ?? "ink"),
				strokeWidth: p.strokeWidth ?? 2.5,
			};
		}
		if (kind === "path") {
			return {
				fill: paint(p.fill ?? "none"),
				stroke: paint(p.stroke ?? "ink"),
				strokeWidth: p.strokeWidth ?? 2.5,
			};
		}
		return {
			fill: paint(p.fill ?? "primary"),
			stroke: paint(p.stroke ?? "none"),
			strokeWidth: p.strokeWidth ?? 0,
		};
	}

	let defs;
	const markers = new Map();
	function markerFor(color) {
		const value = paint(color);
		if (markers.has(value)) {
			return markers.get(value);
		}
		const id = String(markers.size);
		const marker = el(
			"marker",
			{
				id: `arrow-${id}`,
				viewBox: "0 0 10 10",
				refX: "8",
				refY: "5",
				markerWidth: "7",
				markerHeight: "7",
				orient: "auto-start-reverse",
			},
			defs,
		);
		el("path", { d: "M 0 0 L 10 5 L 0 10 z", fill: value }, marker);
		markers.set(value, id);
		return id;
	}

	function place(node, kind, p) {
		switch (kind) {
			case "rect":
				node.setAttribute("x", p.x);
				node.setAttribute("y", p.y);
				node.setAttribute("width", Math.max(0, p.w));
				node.setAttribute("height", Math.max(0, p.h));
				node.setAttribute("rx", p.r ?? 6);
				break;
			case "circle":
				node.setAttribute("cx", p.x);
				node.setAttribute("cy", p.y);
				node.setAttribute("r", Math.max(0, p.r));
				break;
			case "line":
				node.setAttribute("x1", p.x1);
				node.setAttribute("y1", p.y1);
				node.setAttribute("x2", p.x2);
				node.setAttribute("y2", p.y2);
				break;
			case "text":
				node.setAttribute("x", p.x);
				node.setAttribute("y", p.y);
				break;
			case "node":
				node.setAttribute("transform", `translate(${p.x} ${p.y})`);
				break;
		}
	}

	function buildNode(group, p) {
		group.replaceChildren();
		const size = p.size ?? 14;
		const label = String(p.text ?? "");
		const width = Math.max(p.w ?? 0, label.length * size * 0.58 + 26);
		const height = p.h ?? size * 2.3;
		const box = el(
			"rect",
			{
				x: -width / 2,
				y: -height / 2,
				width,
				height,
				rx: Math.min(14, height / 2),
				fill: paint(p.fill ?? "panel"),
				stroke: paint(p.stroke ?? "line"),
				"stroke-width": 2,
			},
			group,
		);
		if (p.changed && !reduced) {
			box.animate(
				[
					{ transform: "scale(1)" },
					{ transform: "scale(1.12)" },
					{ transform: "scale(1)" },
				],
				{ duration: 420, easing: "ease-out" },
			);
		}
		el(
			"text",
			{
				x: 0,
				y: 1,
				"text-anchor": "middle",
				"dominant-baseline": "middle",
				"font-size": size,
				"font-weight": 600,
				fill: paint(p.color ?? "ink"),
			},
			group,
		).textContent = label;
	}

	/** The numbers of `kind` `e` of the way from `from` to `to`; everything else as in `to`. */
	function between(kind, from, to, e) {
		const mixed = { ...to };
		for (const name of numeric[kind]) {
			if (typeof from[name] === "number" && typeof to[name] === "number") {
				mixed[name] = from[name] + (to[name] - from[name]) * e;
			}
		}
		return mixed;
	}

	/** Keeps the drawn elements by key and moves them from one frame to the next. */
	function makeStage(svg) {
		const live = new Map();
		let raf = 0;

		/** The element drawn for `key`, made anew (rising in) when it is new or changed kind. */
		function entryFor(key, kind, p) {
			const kept = live.get(key);
			if (kept && kept.kind === kind) {
				return kept;
			}
			kept?.node.remove();
			const node = el(kind === "node" ? "g" : kind, {}, svg);
			const entry = { kind, node, now: { ...p } };
			live.set(key, entry);
			place(node, kind, p);
			if (!reduced) {
				node.animate(
					[
						// biome-ignore lint/security/noSecrets: an animation keyframe, not a secret
						{ opacity: 0, transform: "translateY(6px)" },
						{ opacity: 1, transform: "none" },
					],
					{ duration: 380, easing: "ease-out" },
				);
			}
			return entry;
		}

		/** Fades out and removes what the new frame no longer draws. */
		function removeGone(specs) {
			for (const [key, entry] of live) {
				if (specs.has(key)) {
					continue;
				}
				live.delete(key);
				if (reduced) {
					entry.node.remove();
				} else {
					entry.node.animate(
						[{ opacity: entry.node.style.opacity || 1 }, { opacity: 0 }],
						{ duration: 220 },
					).onfinish = () => entry.node.remove();
				}
			}
		}

		/** Moves every element from its old numbers to its new ones over the glide. */
		function glideAll(tweens) {
			const start = performance.now();
			const frame = (now) => {
				const t = glide === 0 ? 1 : Math.min(1, (now - start) / glide);
				const e = ease(t);
				for (const { entry, kind, from, to } of tweens) {
					place(entry.node, kind, between(kind, from, to, e));
				}
				if (t < 1) {
					raf = requestAnimationFrame(frame);
				}
			};
			raf = requestAnimationFrame(frame);
		}

		return function render(specs, focus) {
			cancelAnimationFrame(raf);
			const tweens = [];
			for (const [key, { kind, props }] of specs) {
				const p = normalise(kind, props);
				const dim =
					focus && !focus.some((f) => key === f || key.startsWith(`${f}:`));
				const entry = entryFor(key, kind, p);
				if (kind === "node") {
					buildNode(entry.node, p);
				}
				applyStyle(entry.node, kind, p, dim);
				if (p.changed && kind !== "node" && !reduced) {
					entry.node.animate(
						[
							// biome-ignore lint/security/noSecrets: an animation keyframe, not a secret
							{ filter: "brightness(1)" },
							{ filter: "brightness(1.6)" },
							// biome-ignore lint/security/noSecrets: an animation keyframe, not a secret
							{ filter: "brightness(1)" },
						],
						{ duration: 480 },
					);
				}
				const from = entry.now;
				entry.now = { ...p };
				tweens.push({ entry, kind, from, to: p });
			}
			removeGone(specs);
			glideAll(tweens);
		};
	}

	/** Controls for a parameter: options become segmented buttons, a min and max a slider. */
	function makeControl(parent, key, spec, onChange) {
		const wrap = html("div", "kit-param", parent);
		html("span", "kit-param-label", wrap, spec.label ?? key);
		const value = () => spec.value;
		if (Array.isArray(spec.options)) {
			const group = html("div", "kit-segments", wrap);
			const buttons = spec.options.map((option) => {
				const button = html(
					"button",
					"kit-segment",
					group,
					`${option}${spec.unit ? ` ${spec.unit}` : ""}`,
				);
				button.type = "button";
				button.onclick = () => {
					spec.value = option;
					for (const [i, b] of buttons.entries()) {
						b.setAttribute("aria-pressed", String(spec.options[i] === option));
					}
					onChange();
				};
				button.setAttribute("aria-pressed", String(option === spec.value));
				return button;
			});
		} else {
			const input = html("input", "kit-slider", wrap);
			Object.assign(input, {
				type: "range",
				min: spec.min ?? 0,
				max: spec.max ?? 100,
				step: spec.step ?? 1,
				value: spec.value,
			});
			const shown = html(
				"span",
				"kit-param-value",
				wrap,
				`${fmt(spec.value)}${spec.unit ? ` ${spec.unit}` : ""}`,
			);
			input.oninput = () => {
				spec.value = Number(input.value);
				shown.textContent = `${fmt(spec.value)}${spec.unit ? ` ${spec.unit}` : ""}`;
				onChange();
			};
		}
		return value;
	}

	const clone = (value) =>
		typeof structuredClone === "function"
			? structuredClone(value)
			: JSON.parse(JSON.stringify(value));

	globalThis.Kit = {
		fmt,
		color: palette,
		/**
		 * One visual. A scene with `step` is a sequence the learner steps through; without, it is a
		 * figure, and with `params` an explorable that redraws as controls change.
		 */
		scene(config) {
			const [W, H] = config.size || [640, 320];
			const root = html("div", "kit", document.getElementById("kit-root"));
			const svg = el(
				"svg",
				{
					viewBox: `0 0 ${W} ${H}`,
					class: "kit-picture",
					role: "img",
					"aria-label": config.title || "A visual",
				},
				root,
			);
			defs = el("defs", {}, svg);
			const render = makeStage(svg);
			const caption = html("p", "kit-caption", root);
			caption.setAttribute("aria-live", "polite");
			const params = Object.fromEntries(
				Object.entries(config.params || {}).map(([k, spec]) => [
					k,
					{ ...spec },
				]),
			);
			const p = () =>
				Object.fromEntries(
					Object.entries(params).map(([k, spec]) => [k, spec.value]),
				);
			const steps = typeof config.step === "function";
			const maxSteps = config.maxSteps ?? 60;
			// frames[i] is the state after i steps, with its caption and focus.
			let frames = [];
			let index = 0;
			let playing = 0;

			const startFrame = () => ({
				state: config.init ? config.init(p()) : {},
				caption: config.start?.caption ?? "",
				focus: config.start?.focus,
			});
			const extend = () => {
				if (!steps || frames.length > maxSteps) {
					return false;
				}
				const last = frames.at(-1);
				const state = clone(last.state);
				const result = config.step(state, p(), frames.length);
				if (!result) {
					return false;
				}
				frames.push({
					state,
					caption: result.caption ?? "",
					focus: result.focus,
				});
				return true;
			};
			const ctx = (i) => ({
				i,
				p: p(),
				// biome-ignore lint/style/useNamingConvention: W and H are the scene API the tutor writes against (ctx.W, ctx.H)
				W,
				// biome-ignore lint/style/useNamingConvention: W and H are the scene API the tutor writes against (ctx.W, ctx.H)
				H,
				narrow: root.clientWidth < 480,
				prev: frames[i - 1]?.state ?? null,
				color: palette,
				fmt,
				changed: (fn) =>
					i > 0 &&
					JSON.stringify(fn(frames[i].state)) !==
						JSON.stringify(fn(frames[i - 1].state)),
			});

			const draw = () => {
				const frame = frames[index];
				const drawer = makeDrawer();
				config.draw(drawer.api, frame.state, ctx(index));
				render(drawer.specs, frame.focus);
				caption.textContent = frame.caption;
				caption.hidden = !frame.caption;
				if (bar) {
					showBar();
				}
			};
			/** Pause while playing; at the end with nothing more, play again from the start. */
			const playLabel = (more) => {
				if (playing) {
					return "Pause";
				}
				return index > 0 && !more ? "Replay" : "Play";
			};
			/** The step bar: what can be pressed now, and which step this is. */
			const showBar = () => {
				back.disabled = index === 0;
				const more = index < frames.length - 1 || canExtend();
				next.disabled = !more;
				play.textContent = playLabel(more);
				counter.textContent = index === 0 ? "Start" : `Step ${index}`;
			};
			let ended = false;
			const canExtend = () => !ended && frames.length <= maxSteps;
			const forward = () => {
				if (index === frames.length - 1 && !extend()) {
					ended = true;
				}
				if (index < frames.length - 1) {
					index++;
				}
				draw();
				return index < frames.length - 1 || canExtend();
			};
			const stop = () => {
				clearInterval(playing);
				playing = 0;
			};

			let bar;
			let back;
			let next;
			let play;
			let counter;
			if (steps) {
				bar = html("div", "kit-bar", root);
				back = html("button", "kit-button", bar, "Back");
				play = html("button", "kit-button kit-play", bar, "Play");
				next = html("button", "kit-button kit-next", bar, "Next");
				counter = html("span", "kit-counter", bar, "Start");
				for (const b of [back, play, next]) {
					b.type = "button";
				}
				back.onclick = () => {
					stop();
					index = Math.max(0, index - 1);
					draw();
				};
				next.onclick = () => {
					stop();
					forward();
				};
				play.onclick = () => {
					if (playing) {
						stop();
						draw();
						return;
					}
					if (index > 0 && index === frames.length - 1 && ended) {
						index = 0;
					}
					playing = setInterval(() => {
						if (!forward()) {
							stop();
							draw();
						}
					}, config.stepMs ?? 1400);
					draw();
				};
				addEventListener("keydown", (event) => {
					if (event.key === "ArrowRight") {
						next.click();
					}
					if (event.key === "ArrowLeft") {
						back.click();
					}
					if (event.key === " ") {
						event.preventDefault();
						play.click();
					}
				});
			}
			const controls =
				Object.keys(params).length > 0
					? html("div", "kit-params", root)
					: undefined;
			for (const [key, spec] of Object.entries(params)) {
				makeControl(controls, key, spec, () => {
					// A change applies from the current step on: what came before stays as it was.
					if (steps) {
						frames = frames.slice(0, index + 1);
						ended = false;
					} else {
						frames = [startFrame()];
					}
					if (!steps && config.init) {
						frames[0].state = config.init(p());
					}
					draw();
				});
			}
			frames = [startFrame()];
			draw();
			new ResizeObserver(() => draw()).observe(root);
		},
	};
})();
