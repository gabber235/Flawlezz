/**
 * What happened in a test's film, told to Fearlezz so it times the film by what happened in it
 * rather than from its first frame. Without it, an answer that arrives a little later or a fade
 * caught at another step makes every film differ from the base's on every run.
 *
 * Fearlezz reads these as lines of `proof.jsonl`:
 *
 * - a mark is a moment the learner acted (typed, pressed, dragged) or the film's camera moved:
 *   what follows is timed from it, so a slower run before it does not shift the rest of the film;
 * - a free span is a stretch that takes different each run: only the state it ends on is
 *   compared, and what follows is timed from its end. The scene loading, the curtain, and the wait
 *   for each answer of the engine are free: the engine answers a little sooner or later each run,
 *   and what the screen does with an answer is timed from when it arrived.
 *
 * Moments are taken on the wall clock and placed in the film by the wall clock at its first
 * frame, which the recorder reports (stage.ts). A mark is taken just before its action, so the
 * change it causes always lands after it.
 */
import type { Page } from "@playwright/test";

/** A wall clock moment, or the film's first frame, which is known only once the film is done. */
type Moment = number | "first frame";

/** One line Fearlezz reads, before the film's first frame is known. */
type Line =
	| {
			readonly kind: "mark";
			readonly name: string;
			readonly wall: number;
			readonly hidden: boolean;
	  }
	| {
			readonly kind: "span";
			readonly name: string;
			readonly from: Moment;
			readonly to: number;
	  };

/** What one filmed page has said so far. */
interface Timeline {
	readonly lines: Line[];
	/** The opening, or the curtain: a free stretch that ends once the screen holds still. */
	open: { readonly name: string; readonly from: Moment } | undefined;
	/** Whether the curtain hides the page, so nothing on it is seen and nothing is marked. */
	curtained: boolean;
	/** The last moment the film is timed from: a mark, an answer, or the end of the opening. */
	since: Moment;
}

const timelines = new WeakMap<Page, Timeline>();

/**
 * What the page tells the timeline: the learner acted, the engine answered, or something on
 * screen started or stopped moving by itself.
 */
type Heard = "presses" | "types" | "fills in" | "answer" | "moving" | "still";

/** Ends the open free stretch at `now`, unless the curtain still hides the page. */
function close(timeline: Timeline, now: number): void {
	if (timeline.open && !timeline.curtained) {
		timeline.lines.push({
			kind: "span",
			name: timeline.open.name,
			from: timeline.open.from,
			to: now,
		});
		timeline.open = undefined;
		timeline.since = now;
	}
}

/**
 * An answer of the engine arrived now: the wait for it, from the last moment the film is timed
 * from, is free, so what the screen does with it is timed from its arrival. While the opening or
 * the curtain is free anyway, it changes nothing.
 */
function answered(timeline: Timeline, now: number): void {
	if (timeline.open) {
		return;
	}
	timeline.lines.push({
		kind: "span",
		name: "the engine answers",
		from: timeline.since,
		to: now,
	});
	timeline.since = now;
}

/**
 * A stretch from `from` to `to` that takes different each run, such as a motion: only the state
 * it ends on is compared, and the film is timed from its end. Behind the curtain it says nothing.
 */
function free(
	timeline: Timeline,
	name: string,
	from: number,
	to: number,
): void {
	if (timeline.curtained) {
		return;
	}
	timeline.lines.push({ kind: "span", name, from, to });
	if (timeline.since === "first frame" || timeline.since < to) {
		timeline.since = to;
	}
}

/** Name of the page function that tells the timeline what it `Heard`. */
const binding = "lookFilmHeard";

/**
 * Starts the timeline of a filmed page, before it opens anything. The film opens on a free
 * stretch, the scene loading, which ends once the screen first holds still or the learner acts.
 * The page then tells it each press and key of the learner, which it marks, however the test made
 * them, and each answer of the engine. A visual is a sandboxed frame the page cannot reach, so
 * what happens inside one is marked by the helper or test that does it (film.ts).
 */
export async function startTimeline(page: Page): Promise<void> {
	const timeline: Timeline = {
		lines: [],
		open: { name: "the scene opens", from: "first frame" },
		curtained: false,
		since: "first frame",
	};
	timelines.set(page, timeline);
	// The frames (the page and each visual) where something moves, and since when any has.
	const movingFrames = new Set<unknown>();
	let movingSince = 0;
	await page.exposeBinding(binding, ({ frame }, heard: Heard) => {
		const now = Date.now();
		if (heard === "answer") {
			answered(timeline, now);
		} else if (heard === "moving") {
			if (movingFrames.size === 0) {
				movingSince = now;
			}
			movingFrames.add(frame);
		} else if (heard === "still") {
			if (movingFrames.delete(frame) && movingFrames.size === 0) {
				free(timeline, "the screen moves", movingSince, now);
			}
		} else {
			mark(page, `the learner ${heard}`, { hidden: true });
		}
	});
	await page.addInitScript((name) => {
		const tell = (heard: Heard) => {
			(globalThis as unknown as Record<string, (heard: Heard) => void>)[name]?.(
				heard,
			);
		};
		// Only what the browser's input made: the screen's own events are part of what it shows.
		addEventListener(
			"pointerdown",
			(event) => event.isTrusted && tell("presses"),
			true,
		);
		// A key that types fires its input while it is down; text put in at once (Playwright's
		// `fill`) fires an input with no key down, which is the learner filling in a field.
		let keyDown = false;
		addEventListener(
			"keydown",
			(event) => {
				keyDown = true;
				if (event.isTrusted) {
					tell("types");
				}
			},
			true,
		);
		addEventListener(
			"keyup",
			() => {
				keyDown = false;
			},
			true,
		);
		addEventListener(
			"input",
			(event) => event.isTrusted && !keyDown && tell("fills in"),
			true,
		);
		// A fade or a slide is recorded at a few frames a second, each run at another point of it, so
		// its frames between start and end differ from run to run; while any finite animation runs
		// (endless ones, such as the typing dots, never end), the film is free.
		let was = false;
		const look = () => {
			const now = document
				.getAnimations()
				.some(
					(animation) =>
						animation.playState === "running" &&
						animation.effect?.getTiming().iterations !==
							Number.POSITIVE_INFINITY,
				);
			if (now !== was) {
				was = now;
				tell(now ? "moving" : "still");
			}
			requestAnimationFrame(look);
		};
		requestAnimationFrame(look);
		// The engine's events reach the screen as messages of its event streams (keepalives are
		// comments, which fire none). This listener comes before the screen's own, so the answer is
		// told before the screen shows anything of it.
		const Native = globalThis.EventSource;
		globalThis.EventSource = class extends Native {
			constructor(url: string | URL, init?: EventSourceInit) {
				super(url, init);
				this.addEventListener("message", () => tell("answer"));
			}
		};
	}, binding);
}

/** Whether `page` is being filmed. */
export function filming(page: Page): boolean {
	return timelines.has(page);
}

/**
 * Marks a moment in the film, just before what it names happens. A test names the moments a
 * reviewer should see on the film's timeline; the helpers mark each action of the learner
 * `hidden`, so the film is timed from it without crowding the timeline. Nothing is marked while
 * the curtain hides the page, and on a page that is not filmed this does nothing.
 */
export function mark(
	page: Page,
	name: string,
	{ hidden = false }: { hidden?: boolean } = {},
): void {
	const timeline = timelines.get(page);
	if (!timeline || timeline.curtained) {
		return;
	}
	const now = Date.now();
	close(timeline, now);
	timeline.lines.push({ kind: "mark", name, wall: now, hidden });
	timeline.since = now;
}

/**
 * Says a move the test draws itself frame by frame (film.ts: the camera) starts now, which the
 * browser cannot see as an animation: the film is free until the function it returns is called.
 */
export function moving(page: Page, name: string): () => void {
	const from = Date.now();
	return () => {
		const timeline = timelines.get(page);
		if (timeline) {
			free(timeline, name, from, Date.now());
		}
	};
}

/** Says the screen holds still now (stage.ts `settled`), which ends the opening's free stretch. */
export function steady(page: Page): void {
	const timeline = timelines.get(page);
	if (timeline) {
		close(timeline, Date.now());
	}
}

/**
 * Says the curtain is down from now (film.ts): what happens behind it is not seen, so it is one
 * free stretch until the curtain opens. A curtain closed before the scene opens keeps the film
 * free from its first frame.
 */
export function curtainDown(page: Page, name: string): void {
	const timeline = timelines.get(page);
	if (!timeline) {
		return;
	}
	timeline.open ??= { name, from: Date.now() };
	timeline.curtained = true;
}

/** Says the curtain is up, its fade done: the free stretch behind it ends here. */
export function curtainUp(page: Page): void {
	const timeline = timelines.get(page);
	if (!timeline) {
		return;
	}
	timeline.curtained = false;
	close(timeline, Date.now());
}

/**
 * The lines Fearlezz reads for the film `film` (its path below `$FEARLEZZ_OUT`), whose first
 * frame the recorder took at wall clock moment `start`; a stretch still open runs to the end.
 */
export function timelineLines(
	page: Page,
	film: string,
	start: number,
): object[] {
	const timeline = timelines.get(page);
	if (!timeline) {
		return [];
	}
	timeline.curtained = false;
	close(timeline, Date.now());
	const wall = (at: Moment) => (at === "first frame" ? start : at);
	return [
		{ kind: "start", film, wall: start },
		...timeline.lines.map((line) =>
			line.kind === "mark"
				? {
						kind: "mark",
						film,
						name: line.name,
						wall: line.wall,
						hidden: line.hidden,
					}
				: {
						kind: "span",
						film,
						name: line.name,
						// biome-ignore lint/style/useNamingConvention: Fearlezz names these fields of proof.jsonl
						wall_start: wall(line.from),
						// biome-ignore lint/style/useNamingConvention: Fearlezz names these fields of proof.jsonl
						wall_end: line.to,
						timing: "free",
					},
		),
	];
}
