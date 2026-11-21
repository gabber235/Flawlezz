/**
 * The showcase's scenes (screen/look/showcase.look.ts): what a newcomer sees in the README. Each
 * shows one thing Flawlezz does, in a subject of its own, with content made to be looked at rather
 * than to pin down a state. The tutor is named as a learner signed in through OpenRouter sees it.
 */
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import type { MaterialLibrary } from "../library/library.ts";
import type { Page } from "../page.ts";
import type { Scene } from "./scenes.ts";

const tutor = "Anthropic: Claude Opus 5.5";
const done = fauxAssistantMessage("");

/**
 * How the average of n dice spreads, worked out exactly (no random rolls, so every run draws the
 * same) and drawn as its density at 26 points from 1 to 6. One die is flat; as the learner drags n
 * up, the bars gather into a bell around 3.5.
 */
const averages = `Kit.scene({
  title: "Where the average of n dice lands",
  size: [640, 340],
  params: { n: { label: "Dice per average", min: 1, max: 20, value: 1 } },
  init: (p) => {
    let ways = [1];
    for (let die = 0; die < p.n; die++) {
      const next = new Array(ways.length + 6).fill(0);
      ways.forEach((w, sum) => { for (let face = 1; face <= 6; face++) next[sum + face] += w / 6; });
      ways = next;
    }
    // The average of n dice is (n + k) / n for k = 0 to 5n, each about 1 / n apart.
    const at = (k) => (ways[p.n + k] ?? 0) * p.n;
    const bars = Array.from({ length: 26 }, (_, i) => {
      const k = (i / 5) * p.n;
      const low = Math.floor(k);
      return at(low) + (at(low + 1) - at(low)) * (k - low);
    });
    return { n: p.n, bars };
  },
  start: { caption: "Each bar is how often the average lands there." },
  draw(d, s) {
    const colors = s.bars.map((_, i) => (Math.abs(i - 12.5) < 3 ? "primary" : "soft"));
    d.bars("bars", { x: 30, y: 30, w: 580, h: 230, values: s.bars, max: 1.05, colors, gap: 3 });
    for (let pip = 1; pip <= 6; pip++) {
      d.text("pip" + pip, { x: 30 + ((pip - 1) * 5 + 0.5) * (580 / 26), y: 282, text: String(pip), anchor: "middle", size: 14, fill: "soft" });
    }
    d.text("says", {
      x: 320, y: 318, anchor: "middle", size: 17, weight: 600,
      text: s.n === 1 ? "One die: every face as likely as the next" : s.n + " dice: the averages bunch up around 3.5",
    });
  },
});`;

/**
 * A throw the learner aims by hand: they drag the arrow's tip, its direction is the launch angle and
 * its length the speed. The faint arc is the other angle that lands in the same spot, and a mark
 * shows the furthest any throw at this speed can go.
 */
const throwing = `Kit.scene({
  title: "How far a throw goes",
  size: [640, 360],
  params: {
    angle: { min: 15, max: 75, step: 1, value: 20, unit: "°", control: false },
    speed: { min: 12, max: 24, step: 1, value: 20, unit: "m/s", control: false },
  },
  drags: {
    aim: (x, y) => ({
      angle: (Math.atan2(320 - y, x - 40) * 180) / Math.PI,
      speed: Math.hypot(x - 40, 320 - y) / 6,
    }),
  },
  start: { caption: "Drag the arrow's tip: aim it, and pull it longer to throw harder." },
  draw(d, s, ctx) {
    const x0 = 40, y0 = 320, scale = 9.5, g = 9.81, v = ctx.p.speed, deg = ctx.p.angle;
    const f = (n) => n.toFixed(1);
    const range = (a) => (v * v * Math.sin((2 * a * Math.PI) / 180)) / g;
    const arc = (a) => {
      const r = (a * Math.PI) / 180, flight = (2 * v * Math.sin(r)) / g;
      let path = "";
      for (let i = 0; i <= 48; i++) {
        const t = (flight * i) / 48;
        const x = v * Math.cos(r) * t, y = v * Math.sin(r) * t - (g * t * t) / 2;
        path += (i ? "L" : "M") + f(x0 + x * scale) + " " + f(y0 - y * scale) + " ";
      }
      return path;
    };
    const far = range(deg), best = (v * v) / g, twin = 90 - deg;
    const r = (deg * Math.PI) / 180, tip = [x0 + Math.cos(r) * v * 6, y0 - Math.sin(r) * v * 6];
    d.line("ground", { from: [20, y0], to: [620, y0], stroke: "line", strokeWidth: 3 });
    d.line("best", { from: [x0 + best * scale, y0 - 14], to: [x0 + best * scale, y0 + 14], stroke: "sun", strokeWidth: 4 });
    d.text("best-label", { x: x0 + best * scale, y: y0 + 32, text: "furthest: " + f(best) + " m", anchor: "middle", size: 14, fill: "soft" });
    // The other angle that lands in the same spot, named above where both land; near 45° the two
    // arcs nearly meet, so it steps aside.
    if (Math.abs(twin - deg) >= 8) {
      d.path("twin", { d: arc(twin), stroke: "soft", strokeWidth: 2, dashed: true, opacity: 0.6 });
      d.text("twin-label", { x: x0 + far * scale, y: y0 - 22, text: twin + "° lands here too", anchor: "middle", size: 14, fill: "soft" });
    }
    d.path("arc", { d: arc(deg), stroke: "primary", strokeWidth: 3 });
    d.circle("ball", { x: x0 + far * scale, y: y0, r: 9, fill: "coral" });
    d.arrow("arrow", { from: [x0, y0], to: tip, stroke: "ink", strokeWidth: 4 });
    d.circle("aim", { x: tip[0], y: tip[1], r: 14, fill: "primary", stroke: "panel", strokeWidth: 3 });
    d.text("says", {
      x: 320, y: 28, anchor: "middle", size: 17, weight: 600,
      text: deg + "° at " + v + " m/s: it lands " + f(far) + " m away" + (deg === 45 ? ", the furthest it can" : ""),
    });
  },
});`;

/**
 * The learner drags the sun across the sky. The beam is just as wide at every height, so a low sun
 * spreads it over more ground and each square metre gets less; the sky marks where the sun stands
 * at noon in winter and in summer (at about 52° north), and the meter shows the light per square metre.
 */
const sunlight = `Kit.scene({
  title: "The same sunlight, at different heights",
  size: [640, 360],
  params: { height: { min: 12, max: 78, step: 1, value: 15, unit: "°", control: false } },
  drags: { sun: (x, y) => ({ height: (Math.atan2(300 - y, 345 - x) * 180) / Math.PI }) },
  start: { caption: "Drag the sun across the sky." },
  draw(d, s, ctx) {
    const ground = 300, cx = 345, sky = 230, beam = 70, h = ctx.p.height, a = (h * Math.PI) / 180;
    const f = (n) => n.toFixed(1);
    const at = (deg, r) => [cx - Math.cos((deg * Math.PI) / 180) * r, ground - Math.sin((deg * Math.PI) / 180) * r];
    const foot = beam / Math.sin(a), left = cx - foot / 2, right = cx + foot / 2;
    const dx = -Math.cos(a) * sky, dy = -Math.sin(a) * sky;
    let track = "";
    for (let deg = 8; deg <= 82; deg += 2) {
      const [x, y] = at(deg, sky);
      track += (deg === 8 ? "M" : "L") + f(x) + " " + f(y) + " ";
    }
    d.path("track", { d: track, stroke: "line", strokeWidth: 2, dashed: true });
    for (const [key, deg, text] of [["winter", 15, "winter noon"], ["summer", 62, "summer noon"]]) {
      // Outside the arc and ending at it, so the sun passing over never hides the words.
      const [x, y] = at(deg, sky), [tx, ty] = at(deg, sky + 30);
      d.circle(key, { x, y, r: 4, fill: "soft" });
      d.text(key + "-label", { x: tx, y: ty, text, anchor: "end", size: 14, fill: "soft" });
    }
    d.path("beam", {
      d: "M " + f(left) + " " + ground + " L " + f(right) + " " + ground + " L " + f(right + dx) + " " + f(ground + dy) + " L " + f(left + dx) + " " + f(ground + dy) + " Z",
      fill: "sun", stroke: "sun", strokeWidth: 1, opacity: 0.4,
    });
    d.line("ground", { from: [20, ground], to: [540, ground], stroke: "line", strokeWidth: 3 });
    d.line("patch", { from: [left, ground], to: [right, ground], stroke: "coral", strokeWidth: 6 });
    const [sx, sy] = at(h, sky);
    d.circle("sun", { x: sx, y: sy, r: 22, fill: "sun", stroke: "panel", strokeWidth: 3 });
    const share = Math.sin(a), top = 90, tall = 210;
    d.rect("meter", { x: 572, y: top, w: 36, h: tall, r: 6, fill: "panel", stroke: "line" });
    d.rect("light", { x: 572, y: top + tall * (1 - share), w: 36, h: tall * share, r: 6, fill: "sun" });
    d.text("meter-value", { x: 590, y: top - 12, text: Math.round(share * 100) + "%", anchor: "middle", size: 16, weight: 600 });
    d.text("meter-label", { x: 590, y: ground + 26, text: "light per m²", anchor: "middle", size: 14, fill: "soft" });
    d.text("says", {
      x: 300, y: 340, anchor: "middle", size: 17, weight: 600,
      text: "Sun at " + h + "°: the light covers " + (1 / share).toFixed(1) + "× the ground",
    });
  },
});`;

const printingPress: Page = {
	url: "https://en.wikipedia.org/wiki/Printing_press",
	site: "Wikipedia",
	title: "Printing press",
	text: "Around 1440, Johannes Gutenberg introduced the printing press to Europe. His newly devised hand mould made possible the precise and rapid creation of metal movable type in large quantities. By 1500, printing presses in operation throughout Western Europe had already produced more than twenty million volumes.",
};

/** A learner a few weeks into reading a networking paper: two islands, a lesson's worth of gaps. */
function noteNetworking(library: MaterialLibrary) {
	const ideas = [
		["Networks", "Basics", "knows", "Latency"],
		["Networks", "Basics", "knows", "Bandwidth"],
		["Networks", "Basics", "knows", "Packet loss"],
		["Networks", "Routing", "knows", "Shortest path routing"],
		["Networks", "Routing", "partly", "Routing tables"],
		["Networks", "Routing", "not-yet", "Handover"],
		["Starlink", "Orbits", "knows", "Low Earth orbit"],
		["Starlink", "Orbits", "partly", "Orbital shells"],
		["Starlink", "Links", "not-yet", "Inter-satellite laser links"],
		["Starlink", "Links", "not-yet", "Bent pipe"],
		["Starlink", "Links", "partly", "Ground stations"],
	] as const;
	for (const [island, region, state, idea] of ideas) {
		library.noteKnowledge({
			idea,
			state,
			evidence: `Noted while reading about ${idea.toLowerCase()}.`,
			region,
			island,
		});
	}
}

export const showcase = {
	/**
	 * The hero: the tutor answers a real question with words, a formula and an explorable the
	 * learner drags, so the film shows how Flawlezz teaches.
	 */
	showcaseHero: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				"Three weeks is plenty if we keep a steady pace. Is it mostly calculations, or explaining ideas too?",
			),
			fauxAssistantMessage(
				"Then we'll do both: work a few examples, and make sure you can say why they work. Where do you feel least sure?",
			),
			fauxAssistantMessage(
				"Then let's start where most of it builds: averages. What would you like to understand about them?",
			),
			fauxAssistantMessage(
				[
					fauxText(
						[
							"Because an average **cancels out** the lucky and unlucky rolls.",
							"",
							"One die is just as likely to land on 1 as on 6. Average a few, and the extremes need every die to agree, which is rare. The spread of the average shrinks like",
							"",
							// biome-ignore lint/security/noSecrets: a LaTeX formula, not a secret.
							"$$\\mathrm{SE} = \\frac{\\sigma}{\\sqrt{n}}$$",
							"",
							"See it for yourself:",
						].join("\n"),
					),
					fauxToolCall("show_visual", {
						name: "averages",
						title: "Where the average lands",
						code: averages,
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"Drag the dice up. When does it start to look like a bell?",
			),
		],
	},

	/** Biology: the learner hands over their notes, and the tutor finds out what they know while it reads. */
	showcaseNotes: {
		connected: true,
		tutor,
		reads: [
			["Glycolysis", "Krebs cycle", "Electron transport chain"],
			["ATP yield", "Fermentation"],
		],
		responses: [
			fauxAssistantMessage(
				[
					"Got them, I'm reading now. Before we dive in, let's see what you already know.",
					"",
					":::ask[1 of 3]{#q1 answer=text}",
					"Where in the cell does glycolysis happen?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				[
					":mint[Right, in the cytoplasm.] We can skip that part.",
					"",
					":::ask[2 of 3]{#q2 answer=long}",
					"Why does the cell need oxygen at the very end of respiration?",
					":::",
				].join("\n"),
			),
		],
	},

	/** Physics: a throw the learner aims by hand, to find the angle that goes furthest. */
	showcaseExplore: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				"Good choice: it's all about splitting a throw into sideways and upward motion. Have you seen that split before?",
			),
			fauxAssistantMessage(
				"Great, that's the hard part done. Gravity only pulls on the upward part; the sideways part just keeps going.",
			),
			fauxAssistantMessage("Sure. Let's start with a puzzle about throwing."),
			fauxAssistantMessage(
				[
					fauxText(
						"Guess first: low, high, or somewhere in between? Then aim it yourself.",
					),
					fauxToolCall("show_visual", {
						name: "throwing",
						title: "How far a throw goes",
						code: throwing,
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"Which angle wins? And why do two angles land in the same spot?",
			),
		],
	},

	/** Maths: the learner works a quadratic on the writing pad and sends it; the tutor asks for the root they missed. */
	showcasePad: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				"That's common, and usually it's one step that goes wrong, not the whole method. Which part trips you up?",
			),
			fauxAssistantMessage(
				"Then we'll go slowly there: one move per line, doing the same thing to both sides each time.",
			),
			fauxAssistantMessage(
				"Then let's practise until it feels easy. Ask for one whenever you're ready.",
			),
			fauxAssistantMessage(
				[
					fauxText(
						"Let's do a quadratic. Work it on the pad, one step per line, and send it when you're done.",
					),
					fauxToolCall("show_pad", {
						name: "quadratic",
						title: "Solve for x",
						lines: ["x^2-5x+6=0"],
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Take your time; I'll look when you send it."),
			fauxAssistantMessage(
				"The factoring is right, and x = 2 works. But a product is zero when *either* factor is. What else could x be?",
			),
			fauxAssistantMessage(
				"Yes, both. A quadratic usually has two answers, so always look for the second.",
			),
		],
	},

	/** Programming: a code workspace with a check, which passes once the learner's function works. */
	showcaseCode: {
		connected: true,
		tutor,
		code: true,
		responses: [
			fauxAssistantMessage(
				"Nice, it's a good first language. How far along are you so far: loops, functions, lists, or something else?",
			),
			fauxAssistantMessage(
				"Then you're ready for something real: a small function that works on a list.",
			),
			fauxAssistantMessage("Nice. Want to write a small function together?"),
			fauxAssistantMessage(
				[
					fauxText("Your turn. Finish the function, run it, then press Check."),
					fauxToolCall("show_workspace", {
						name: "words",
						title: "Average word length",
						language: "Python",
						image: "python:3.13-slim",
						files: {
							"main.py":
								'def average_length(words):\n    pass\n\nprint(average_length(["cat", "dog", "owl"]))\n',
						},
						run: ["python3", "main.py"],
						check: {
							files: {
								"test_words.py":
									'from main import average_length\nassert average_length(["cat", "dog", "owl"]) == 3\nassert average_length(["a", "abc"]) == 2\n',
							},
							command: ["python3", "test_words.py"],
						},
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Run it whenever you like."),
			fauxAssistantMessage(
				"It passes. Next: what should it do with an empty list?",
			),
		],
	},

	/** History: the tutor reads a page, quotes it word for word, and marks what it knows from elsewhere. */
	showcaseSources: {
		connected: true,
		tutor,
		pages: [printingPress],
		responses: [
			fauxAssistantMessage(
				"Good topic: it changed how fast ideas could spread. Is it for an essay or for an exam?",
			),
			fauxAssistantMessage(
				"Then you'll want sources you can quote. I'll look things up as we go and show you exactly where they come from.",
			),
			fauxAssistantMessage("Good topic. What would you like to know about it?"),
			fauxAssistantMessage(
				[
					fauxText("Let me look that up."),
					fauxToolCall("read_source", { url: printingPress.url }),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				fauxToolCall("quote", {
					from: printingPress.url,
					quote:
						"His newly devised hand mould made possible the precise and rapid creation of metal movable type in large quantities",
				}),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"So the trick was making type fast, not the press itself. :unsourced[Paper had also become much cheaper by then.] Why would cheap type matter more than a better press?",
			),
		],
	},

	/**
	 * Chemistry: the learner answers a question card out loud. The words show as they speak, the
	 * sum they say is worked out, the card fills in, and "lock it in" locks it.
	 */
	showcaseVoice: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				[
					"Quick one before we balance the reaction.",
					"",
					":::ask[1 of 2]{#q1 answer=number}",
					"How many moles of water are in 36 grams? Water is 18 grams per mole.",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				":mint[Two moles, exactly.] Now: how many moles of hydrogen gas does that take?",
			),
		],
		// The stand ins for the models that listen react to the words heard so far: the sum shows
		// once the learner says it, the answer once they give it.
		sums: (heard) =>
			fauxAssistantMessage(
				fauxToolCall("show_sums", {
					sums: /eighteen/.test(heard)
						? [{ id: "s1", label: "moles of water", expr: "36 / 18" }]
						: [],
				}),
				{ stopReason: "toolUse" },
			),
		answers: (heard) =>
			fauxAssistantMessage(
				fauxToolCall(
					"show_answer",
					/that's two/.test(heard)
						? { draft: "2", from: "so that's two" }
						: { draft: "", from: "" },
				),
				{ stopReason: "toolUse" },
			),
	},

	/**
	 * Economics: a wrong answer gets a question back instead of the correction, the learner finds
	 * the mistake, and the steps they clearly know already are skipped, shown on their map.
	 */
	showcaseThink: {
		connected: true,
		tutor,
		responses: [
			// The learner has been here before, so the tutor opens the chat with a greeting.
			fauxAssistantMessage(
				"# Welcome back\n\nLast time you got the basics of demand down. Ready to look at prices?",
			),
			fauxAssistantMessage(
				[
					"Predict first, then we'll check.",
					"",
					// biome-ignore lint/security/noSecrets: chat markup for a question card, not a secret.
					":::ask[Predict]{#q1 answer=text}",
					"A café doubles the price of its coffee. Does its revenue double too?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				"Let's test that. If a cup costs twice as much, what do you think happens to how many cups people buy?",
			),
			fauxAssistantMessage(
				[
					fauxText(
						":mint[That's it.] Revenue is price times cups, so it depends on how many people walk away. Economists call that **elasticity**.",
					),
					fauxToolCall("show_map", {
						ideas: ["Demand curve", "Law of demand"],
						title: "You skipped two steps",
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"You already know how demand works, so we can skip those two. Next: when does raising a price pay off?",
			),
		],
		known(library) {
			for (const [idea, state] of [
				["Demand curve", "knows"],
				["Law of demand", "knows"],
				["Price elasticity", "partly"],
				["Revenue", "not-yet"],
			] as const) {
				library.noteKnowledge({
					idea,
					state,
					evidence: `Shown in answers about ${idea.toLowerCase()}.`,
					region: "Demand",
				});
			}
		},
	},

	/**
	 * Astronomy: the learner works with the tutor. They say what they don't get and ask to see it,
	 * the tutor shows it, and when they say this way works for them the tutor takes note, ready to
	 * suggest teaching like that once it sees it work again.
	 */
	showcaseWork: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage("Sure. What have you been wondering about?"),
			fauxAssistantMessage(
				"About 150 million km. Its light takes a bit over eight minutes to reach you.",
			),
			fauxAssistantMessage(
				"Good one. Before I explain: what's your best guess for why summer is warmer?",
			),
			fauxAssistantMessage(
				[
					"Good guess, but no: Earth is closest to the sun in January. It's about **angle**. Earth's axis is tilted by about 23°, so for half the year your hemisphere leans toward the sun and the sun climbs higher in the sky.",
					"",
					"When the sun is high, its light hits the ground head on. When it's low, the same light is spread over more ground, so each patch warms less. Longer days add to it: more hours of that stronger light.",
					"",
					"It's also why the seasons are flipped in the southern hemisphere: while you lean toward the sun, they lean away.",
				].join("\n"),
			),
			fauxAssistantMessage(
				[
					fauxText(
						"Sure. Drag the sun from winter up to summer and watch the patch it lights.",
					),
					fauxToolCall("show_visual", {
						name: "sunlight",
						title: "The same sunlight",
						code: sunlight,
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"What happens to the patch as the sun climbs toward summer?",
			),
			fauxAssistantMessage(
				"Good to know. If pictures keep working for you, I'll suggest starting with one from now on.",
			),
		],
	},

	/**
	 * Astronomy, days later: the tutor greets the learner and proposes teaching with a picture
	 * first, from what worked in their last lessons; it counts once they say yes.
	 */
	showcaseWorkLater: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				[
					fauxText(
						[
							"# Welcome back",
							"",
							":::card[Up next]{#next}",
							"Why the poles get **months of daylight**: about 15 minutes.",
							"",
							":button[Start]",
							":::",
						].join("\n"),
					),
					fauxToolCall("propose_teaching_change", {
						rule: "Show a picture before the explanation.",
						why: "In your last two lessons, the picture clicked before the words did.",
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Should I teach you that way from now on?"),
			fauxAssistantMessage(
				fauxToolCall("answer_teaching_change", { answer: "adopt" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Done. Pictures first from now on."),
		],
		known(library) {
			for (const [idea, state] of [
				["Axial tilt", "knows"],
				["Why summer is warmer", "knows"],
				["Polar day", "not-yet"],
			] as const) {
				library.noteKnowledge({
					idea,
					state,
					evidence: `Noted in a lesson on ${idea.toLowerCase()}.`,
					region: "Earth and sun",
				});
			}
		},
	},

	/** Networking: a lesson on a paper the learner is reading ends, and the map lights up what is theirs now. */
	showcaseLesson: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("start_lesson", {
					idea: "Inter-satellite laser links",
					title: "Lasers between satellites",
					why: "Section 4 of the paper leans on it, and you know orbits already.",
					minutes: 25,
				}),
				{ stopReason: "toolUse" },
			),
			done,
			fauxAssistantMessage(
				[
					"Nice work. That was the idea section 4 is built on.",
					"",
					":::card[Up next]{#next}",
					"**Handover**: how a dish switches satellites mid call, about 20 minutes.",
					"",
					":button[Start lesson]",
					":::",
				].join("\n"),
			),
		],
		lessonResponses: [
			fauxAssistantMessage(
				"A satellite over the ocean has no ground station below it. How could your data still reach land?",
			),
			fauxAssistantMessage(
				fauxToolCall("finish_lesson", {
					learned: ["Inter-satellite laser links", "Bent pipe"],
					summary:
						"You can say why lasers between satellites beat bouncing every packet off the ground.",
				}),
				{ stopReason: "toolUse" },
			),
			done,
		],
		known: noteNetworking,
	},

	/** Languages, on the phone: a quick question card on the go. */
	showcasePhone: {
		connected: true,
		tutor,
		responses: [
			fauxAssistantMessage("Perfect for a quick round. Spanish verbs again?"),
			fauxAssistantMessage(
				[
					"Two minutes of Spanish while you wait?",
					"",
					":::ask[1 of 5]{#q1 answer=text}",
					"How do you say *we eat* in Spanish?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				[
					// biome-ignore lint/security/noSecrets: Spanish in chat markup, not a secret.
					":mint[¡Perfecto!] Same pattern for *we drink*?",
					"",
					":::ask[2 of 5]{#q2 answer=text}",
					"How do you say *we drink*?",
					":::",
				].join("\n"),
			),
		],
	},

	/** The models: the tutor on one, quick help on a fast one, from any account the learner connects. */
	showcaseModels: {
		connected: true,
		tutor,
		code: true,
		otherModels: [
			{ id: "sonnet", name: "Anthropic: Claude Sonnet 5.5" },
			{ id: "haiku", name: "Anthropic: Claude Haiku 5.5" },
			{ id: "gpt", name: "OpenAI: GPT-5" },
			{ id: "gemini", name: "Google: Gemini 2.5 Pro" },
			{ id: "mistral", name: "Mistral: Mistral Large" },
			{ id: "deepseek", name: "DeepSeek: DeepSeek V3" },
		],
		backgroundDefaults: { openrouter: ["haiku"] },
	},
} satisfies Readonly<Record<string, Scene>>;
