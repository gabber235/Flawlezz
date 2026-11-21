/**
 * Scenes for the stage: what the scripted tutor says, and the state the engine starts in. The
 * screen's look tests (screen/look) pick a scene, then play the learner through the real
 * screen; every reply comes from the pi-ai faux provider, so a run never reaches a model.
 */
import {
	fauxAssistantMessage,
	fauxText,
	fauxToolCall,
} from "@earendil-works/pi-ai/providers/faux";
import type { Role } from "@flawlezz/protocol";
import type { MaterialLibrary } from "../library/library.ts";
import type { Page } from "../page.ts";
import type { TestAiOptions } from "../test-support.ts";

const done = fauxAssistantMessage("");

const dice = `Kit.scene({
  title: "Averages of 10 dice",
  size: [640, 320],
  init: () => ({ means: [3.4, 3.6, 3.5] }),
  start: { caption: "Each bar is the average of 10 dice." },
  draw(d, s) {
    d.bars("bars", { x: 40, y: 40, w: 560, h: 220, values: s.means, labels: ["first", "second", "third"], color: "primary" });
    d.text("mean", { x: 320, y: 296, text: "they cluster near 3.5", anchor: "middle", size: 16, weight: 600 });
  },
});`;

/**
 * The showcase's explorable: how the average of n dice spreads, worked out exactly (no random
 * rolls, so every run draws the same) and drawn as its density at 26 points from 1 to 6. One die
 * is flat; as the learner drags n up, the bars gather into a bell around 3.5.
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

/** The tutor's name in the showcase, as a learner signed in through OpenRouter sees it. */
const showcaseTutor = "Anthropic: Claude Opus 5.5";

/** A day before the scene (which happens on 16 November 2026), at a time of day in UTC. */
const daysBefore = (days: number, hour: number, minute = 0) =>
	Date.UTC(2026, 10, 16 - days, hour, minute);

/** The ideas of a learner well into a course, by island and region; the first word says how well they know each. */
const wideMap: readonly (readonly [string, string, readonly string[]])[] = [
	[
		"Statistics",
		"Descriptive statistics",
		[
			"knows Mean",
			"knows Median",
			"knows Variance",
			"knows Standard deviation",
			"partly Skewness",
			"knows Percentiles",
		],
	],
	[
		"Statistics",
		"Estimation",
		[
			"partly Standard error",
			"not-yet Sampling distribution",
			"not-yet Confidence interval",
			"not-yet Central limit theorem",
			"partly Bias of an estimator",
		],
	],
	[
		"Statistics",
		"Hypothesis testing",
		[
			"not-yet Null hypothesis",
			"not-yet p-value",
			"not-yet Type I and type II errors",
			"not-yet Statistical power",
		],
	],
	[
		"Probability",
		"Foundations",
		[
			"knows Events and outcomes",
			"knows Conditional probability",
			"partly Bayes' theorem",
			"knows Independence",
		],
	],
	[
		"Probability",
		"Distributions",
		[
			"knows Binomial distribution",
			"partly Normal distribution",
			"not-yet Poisson distribution",
			"partly Expected value",
		],
	],
	[
		"Programming",
		"Python basics",
		[
			"knows Variables",
			"knows Loops",
			"partly Functions",
			"partly List comprehensions",
		],
	],
	[
		"Programming",
		"Working with data",
		[
			"not-yet Reading CSV files",
			"not-yet Plotting a histogram",
			"not-yet Simulating dice",
		],
	],
];

function noteWideMap(library: MaterialLibrary) {
	for (const [island, region, ideas] of wideMap) {
		for (const entry of ideas) {
			const [state, ...words] = entry.split(" ");
			const idea = words.join(" ");
			library.noteKnowledge({
				idea,
				state: state as "knows" | "partly" | "not-yet",
				evidence: `Noted while talking about ${idea.toLowerCase()}.`,
				region,
				island,
			});
		}
	}
}

const standardError: Page = {
	url: "https://en.wikipedia.org/wiki/Standard_error",
	site: "Wikipedia",
	title: "Standard error",
	text: "The standard error (SE) of a statistic is the standard deviation of its sampling distribution or an estimate of that standard deviation. If the statistic is the sample mean, it is called the standard error of the mean (SEM). The standard error is a key ingredient in producing confidence intervals.",
};

/** A model failure as OpenRouter reports one: the reply stops part way and says why. */
const failure = (written: string, why: string) =>
	fauxAssistantMessage(fauxText(written), {
		stopReason: "error",
		errorMessage: why,
	});

/** A main chat from an earlier opening of the app: when it started, and what was said. */
export interface EarlierChat {
	readonly at: number;
	readonly said: readonly (readonly [Role, string])[];
}

/** What the tutor says and whether it is signed in, as the engine tests script them. */
export interface Scene
	extends Pick<
		TestAiOptions,
		| "connected"
		| "responses"
		| "lessonResponses"
		| "reads"
		| "sums"
		| "rejectKeys"
		| "tutor"
	> {
	/** Whether code can run, so the tutor may open a workspace (runs answer from a script). */
	readonly code?: boolean;
	/** What the learner already knows before the scene starts. */
	readonly known?: (library: MaterialLibrary) => void;
	/** Chats from earlier openings of the app, oldest first. */
	readonly earlier?: readonly EarlierChat[];
	/** Pages the tutor can read and quote; every other page is offline. */
	readonly pages?: readonly Page[];
}

export const scenes = {
	/** Nothing signed in yet: the first thing a new learner sees. */
	connect: { connected: false },

	/** Signed in, before the first message. */
	welcome: { connected: true },

	/** Signed in with a model whose name is longer than the bar has room for beside the title. */
	longModelName: {
		connected: true,
		tutor: "Anthropic: Claude Opus 5.5 with extended thinking",
	},

	/** A reply that uses what tutor text can hold: bold, a list, inline and display math. */
	reply: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					"The **standard error** is how far an average usually lands from the truth.",
					"",
					"- It shrinks as you take more samples.",
					"- It is the spread of the averages, not of the data.",
					"",
					"For $n$ samples with spread $\\sigma$:",
					"",
					// biome-ignore lint/security/noSecrets: a LaTeX formula, not a secret.
					"$$\\mathrm{SE} = \\frac{\\sigma}{\\sqrt{n}}$$",
					"",
					"What happens to it when you take four times as many samples?",
				].join("\n"),
			),
		],
	},

	/** A reply with an interactive visual in the middle of its words. */
	visual: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					fauxText("Look at where the averages land."),
					fauxToolCall("show_visual", {
						name: "dice",
						title: "Averages of dice",
						code: dice,
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Step through it, then tell me what you see."),
		],
	},

	/**
	 * A returning learner with a gap: the tutor opens on its own and starts a lesson on it, and the
	 * screen takes the learner into the lesson. (A returning learner always gets that opening turn,
	 * so a scene with knowledge noted never waits for the learner to speak first.)
	 */
	lesson: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("start_lesson", {
					idea: "Sampling distribution",
					title: "Where averages land",
					why: "You know the SE; this is what it is the spread of.",
					minutes: 20,
				}),
				{ stopReason: "toolUse" },
			),
			done,
		],
		lessonResponses: [
			fauxAssistantMessage(
				"Before we start: if you rolled 10 dice and took the average, what number would you expect?",
			),
		],
		known(library) {
			library.noteKnowledge({
				idea: "Sampling distribution",
				state: "not-yet",
				evidence: "Unsure where averages cluster.",
				region: "Estimation",
			});
		},
	},

	/** The tutor opens the writing pad with a starting line. */
	pad: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					fauxText("Try this one on the pad."),
					fauxToolCall("show_pad", {
						name: "roots",
						title: "Solve for x",
						lines: ["x^2-5x+6=0"],
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Write each step on its own line."),
		],
	},

	/**
	 * A returning learner: with knowledge noted, the tutor opens on its own and slides in the map
	 * of what they know, across two regions.
	 */
	map: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("show_map", {
					ideas: ["Standard error", "Sampling distribution"],
					title: "Where you stand",
				}),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"Welcome back. The averages are the gap; the rest you have.",
			),
		],
		known(library) {
			const known = [
				["Mean", "knows", "Descriptive statistics"],
				["Variance", "knows", "Descriptive statistics"],
				["Standard error", "partly", "Estimation"],
				["Sampling distribution", "not-yet", "Estimation"],
				["Confidence interval", "not-yet", "Estimation"],
			] as const;
			for (const [idea, state, region] of known) {
				library.noteKnowledge({
					idea,
					state,
					evidence: `Noted while talking about ${idea.toLowerCase()}.`,
					region,
				});
			}
		},
	},

	/** The tutor opens a code workspace with a file to finish and a check to pass. */
	workspace: {
		connected: true,
		code: true,
		responses: [
			fauxAssistantMessage(
				[
					fauxText("Finish this function, then run the check."),
					fauxToolCall("show_workspace", {
						name: "mean",
						title: "Average of a list",
						language: "Python",
						image: "python:3.13-slim",
						files: { "main.py": "def mean(xs):\n    pass\n" },
						run: ["python3", "main.py"],
						check: {
							files: {
								"check.py": "from main import mean\nassert mean([2, 4]) == 3\n",
							},
							command: ["python3", "check.py"],
						},
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Run it whenever you like."),
		],
	},
	/** The tutor starts answering, then the model fails part way. */
	failing: {
		connected: true,
		responses: [
			failure(
				"The standard error is how far",
				"OpenRouter answered 502: the model's provider is overloaded. Try again in a minute.",
			),
		],
	},

	/** The model's provider refuses the request outright. */
	refusal: {
		connected: true,
		responses: [
			failure(
				"",
				"OpenRouter answered 403: the provider flagged this request and refused to answer it.",
			),
		],
	},

	/** A long reply full of things that can break a layout: long words, an address, code, a table and wide math. */
	long: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					"# The long way round",
					"",
					// biome-ignore lint/security/noSecrets: long unbroken words, to see that they wrap; not a secret
					"German glues words together: a *Donaudampfschifffahrtsgesellschaftskapitänswitwe* is one word, and so is `averageOfTheStandardErrorsAcrossEveryBootstrapResample`.",
					"",
					"The whole story is at https://en.wikipedia.org/wiki/Standard_error#Derivation_for_the_standard_error_of_the_mean_with_correction_for_finite_population_sampling and it is worth a read.",
					"",
					"| Samples | Spread | Standard error | Relative to one sample | Notes |",
					"| --- | --- | --- | --- | --- |",
					"| 1 | 2.0 | 2.000 | 100% | the spread itself |",
					"| 4 | 2.0 | 1.000 | 50% | four times the work, half the error |",
					"| 16 | 2.0 | 0.500 | 25% | sixteen times the work |",
					"",
					"```python",
					"def standard_error(samples: list[float]) -> float:",
					"    return statistics.stdev(samples) / math.sqrt(len(samples))  # the spread of the mean, not of the data",
					"```",
					"",
					// biome-ignore lint/security/noSecrets: a LaTeX formula, not a secret.
					"$$\\mathrm{SE}_{\\bar{x}} = \\frac{s}{\\sqrt{n}} \\sqrt{\\frac{N - n}{N - 1}} \\approx \\frac{1}{\\sqrt{n}} \\sqrt{\\frac{1}{n - 1} \\sum_{i=1}^{n} \\left(x_i - \\bar{x}\\right)^2}$$",
					"",
					...Array.from(
						{ length: 6 },
						(_, index) =>
							`${index + 1}. Step ${index + 1}: take ${4 ** index} samples, average them, and see how far that average lands from the truth.`,
					),
					"",
					"Which row surprises you most?",
				].join("\n"),
			),
		],
	},

	/** Signed in, with chats from earlier openings to look back at. */
	earlier: {
		connected: true,
		earlier: [
			{
				at: daysBefore(6, 19, 5),
				said: [
					["learner", "I have a statistics exam on 5 December."],
					[
						"tutor",
						"Good to know. Is it written or oral, and how long does it take?",
					],
					["learner", "Written, three hours."],
				],
			},
			{
				at: daysBefore(1, 8, 40),
				said: [
					["learner", "What is a standard error, really?"],
					[
						"tutor",
						"It is how far an average usually lands from the truth. It shrinks as you take more samples.",
					],
				],
			},
			{
				at: daysBefore(1, 20, 15),
				said: [
					[
						"learner",
						"Can you help me with the exercises from chapter four about confidence intervals for proportions?",
					],
					["tutor", "Of course. Drop the exercise sheet in and we start."],
				],
			},
		],
	},

	/** The learner adds notes; the tutor reads them in the background and talks meanwhile. */
	material: {
		connected: true,
		reads: [
			["Standard error", "Sampling distribution", "Central limit theorem"],
			["Confidence interval", "Margin of error"],
		],
		responses: [
			fauxAssistantMessage(
				"Thanks, I'm reading it now. What is it for: an exam, or a project?",
			),
		],
	},

	/** Question cards: the tutor asks, the learner locks answers in, and a good one is marked. */
	asks: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					"Let's see where you stand.",
					"",
					":::ask[1 of 3]{#q1 answer=number}",
					"You take four times as many people. By what factor does the standard error change?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				[
					":mint[That's exactly how it works.]",
					"",
					":::ask[2 of 3]{#q2 answer=long}",
					"Why does averaging more samples make the average steadier?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				[
					"That's a fine answer; we will get there.",
					"",
					":::card[Up next]{#next}",
					"You clearly know ==spread== and ==the standard error==. We start one step on: **where averages land**, about 20 minutes.",
					"",
					":button[Start lesson]",
					":::",
					"",
					":::aside",
					"Or keep asking questions first.",
					":::",
				].join("\n"),
			),
		],
	},

	/** The tutor reads a page and quotes it word for word, with where it is from. */
	sources: {
		connected: true,
		pages: [standardError],
		responses: [
			fauxAssistantMessage(
				[
					fauxText("Let me look that up."),
					fauxToolCall("read_source", { url: standardError.url }),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				fauxToolCall("quote", {
					from: standardError.url,
					quote:
						"The standard error (SE) of a statistic is the standard deviation of its sampling distribution",
				}),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"So it is a spread, but of the averages. :unsourced[Most textbooks write it as s over the square root of n.]",
			),
		],
	},

	/** A learner well into a course: the tutor shows the whole map, three islands of ideas. */
	wideMap: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("show_map", {
					ideas: ["Standard error", "Sampling distribution", "p-value"],
					title: "Everything so far",
				}),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"Here is everything so far. Estimation is the next stretch.",
			),
		],
		known: noteWideMap,
	},

	/**
	 * A returning learner with an exam coming: the tutor greets them, pins the exam, proposes the
	 * next step with a fold of detail, and asks to change how it teaches.
	 */
	welcomeBack: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				[
					fauxText(
						[
							"# Welcome back, three weeks to go",
							"",
							":::card[Exam]{#exam pin}",
							"Statistics, **5 December**, written, three hours.",
							":::",
							"",
							":::card[Up next]{#next}",
							"Carry on with **where averages land**: about 20 minutes.",
							"",
							":button[Carry on]",
							":::",
							"",
							":::aside",
							"Or a quick refresher on the standard error first.",
							":::",
							"",
							":::more[Why this one?]",
							"Confidence intervals, the biggest part of your exam, are built on it.",
							":::",
						].join("\n"),
					),
					fauxToolCall("propose_teaching_change", {
						rule: "Show a picture before the formula.",
						why: "In the last two lessons the picture clicked before the formula did.",
					}),
				],
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage("Should I teach you that way from now on?"),
		],
		known(library) {
			library.remember("Statistics exam on 5 December, written, 3 hours");
			library.noteKnowledge({
				idea: "Sampling distribution",
				state: "not-yet",
				evidence: "Unsure where averages cluster.",
				region: "Estimation",
			});
		},
	},

	/** A lesson the learner gets through: the tutor finishes it, and the map lights up what is theirs now. */
	lessonDone: {
		connected: true,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("start_lesson", {
					idea: "Sampling distribution",
					title: "Where averages land",
					why: "You know the SE; this is what it is the spread of.",
					minutes: 20,
				}),
				{ stopReason: "toolUse" },
			),
			done,
			fauxAssistantMessage(
				[
					"Well done. That was the step your exam leans on most.",
					"",
					":::card[Up next]{#next}",
					"**Confidence intervals**, about 25 minutes.",
					"",
					":button[Start lesson]",
					":::",
				].join("\n"),
			),
		],
		lessonResponses: [
			fauxAssistantMessage(
				"Before we start: if you rolled 10 dice and took the average, what number would you expect?",
			),
			fauxAssistantMessage(
				fauxToolCall("finish_lesson", {
					learned: ["Sampling distribution", "Central limit theorem"],
					summary:
						"You can say where averages land and why they bunch up as samples grow.",
				}),
				{ stopReason: "toolUse" },
			),
			done,
		],
		known(library) {
			library.noteKnowledge({
				idea: "Sampling distribution",
				state: "not-yet",
				evidence: "Unsure where averages cluster.",
				region: "Estimation",
			});
			library.noteKnowledge({
				idea: "Central limit theorem",
				state: "not-yet",
				evidence: "Has not met it yet.",
				region: "Estimation",
			});
		},
	},

	/** Nothing signed in, and every key the learner pastes is refused. */
	connectRefused: { connected: false, rejectKeys: true },

	/**
	 * The learner thinks out loud: the sums model writes down the sums it hears. Every call gets
	 * the same complete list, so how often it is asked never changes the picture.
	 */
	voice: {
		connected: true,
		sums: Array.from({ length: 40 }, () =>
			fauxAssistantMessage(
				fauxToolCall("show_sums", {
					sums: [
						{ id: "s1", label: "each box", expr: "1200 - 875" },
						{ id: "s2", label: "all three", expr: "s1 * 3" },
					],
				}),
				{ stopReason: "toolUse" },
			),
		),
	},

	/** A learner the tutor knows a little about, for the settings: a fact kept and a teaching change agreed. */
	settings: {
		connected: true,
		code: true,
		known(library) {
			library.remember("Statistics exam on 5 December, written, 3 hours");
			library.remember("Likes a picture before a formula");
			const change = library.proposeTeaching({
				rule: "Show a picture before the formula.",
				why: "In the last two lessons the picture clicked before the formula did.",
			});
			library.answerTeaching(change.id, { adopt: true });
		},
	},
	/**
	 * The showcase (screen/look/showcase.look.ts): what a newcomer sees first in the README. The
	 * hero: the tutor answers a real question with words, a formula and an explorable the learner
	 * drags, so the picture and the film show how Flawlezz teaches.
	 */
	showcaseHero: {
		connected: true,
		tutor: showcaseTutor,
		responses: [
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

	/**
	 * The showcase's probe: the learner hands over their notes, and while the tutor reads them it
	 * finds out what they already know with a question card, and marks a good answer.
	 */
	showcaseProbe: {
		connected: true,
		tutor: showcaseTutor,
		reads: [
			["Standard error", "Sampling distribution", "Central limit theorem"],
			["Confidence interval", "Margin of error"],
		],
		responses: [
			fauxAssistantMessage(
				[
					"Thanks, I'm reading your notes now. First, let's see what you already know.",
					"",
					":::ask[1 of 3]{#q1 answer=number}",
					"You survey four times as many people. By what factor does the standard error change?",
					":::",
				].join("\n"),
			),
			fauxAssistantMessage(
				fauxToolCall("mark_answer", { ask: "q1", verdict: "spot-on" }),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				[
					":mint[Exactly: four times the people, half the spread.] So we skip that part.",
					"",
					":::ask[2 of 3]{#q2 answer=long}",
					"Why does averaging more samples make the average steadier?",
					":::",
				].join("\n"),
			),
		],
	},

	/** The showcase's map: a learner weeks into a course, every island of what they know at once. */
	showcaseMap: {
		connected: true,
		tutor: showcaseTutor,
		responses: [
			fauxAssistantMessage(
				fauxToolCall("show_map", {
					ideas: ["Mean", "Standard error"],
					title: "Everything so far",
				}),
				{ stopReason: "toolUse" },
			),
			fauxAssistantMessage(
				"Here is everything so far. Descriptive statistics is yours; **estimation** is the next stretch, and your exam leans on it most.",
			),
		],
		known: noteWideMap,
	},
} satisfies Readonly<Record<string, Scene>>;

/** The scenes the stage can start; the look tests name them. */
export type SceneName = keyof typeof scenes;
