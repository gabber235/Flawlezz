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
import type { MaterialLibrary } from "../library/library.ts";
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

/** What the tutor says and whether it is signed in, as the engine tests script them. */
export interface Scene
	extends Pick<TestAiOptions, "connected" | "responses" | "lessonResponses"> {
	/** Whether code can run, so the tutor may open a workspace (runs answer from a script). */
	readonly code?: boolean;
	/** What the learner already knows before the scene starts. */
	readonly known?: (library: MaterialLibrary) => void;
}

export const scenes = {
	/** Nothing signed in yet: the first thing a new learner sees. */
	connect: { connected: false },

	/** Signed in, before the first message. */
	welcome: { connected: true },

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
} satisfies Readonly<Record<string, Scene>>;

/** The scenes the stage can start; the look tests name them. */
export type SceneName = keyof typeof scenes;
