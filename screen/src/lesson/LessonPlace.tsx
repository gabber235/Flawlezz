import { useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import type { Lesson, Library } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ConversationPane } from "../chat/ConversationPane.tsx";
import { WorldMap } from "../map/WorldMap.tsx";
import { mapModel } from "../map/world.ts";
import { useStage } from "../map/use-stage.ts";
import { Burst } from "../juice/Burst.tsx";
import { juice, useJuiceRun } from "../juice/juice.ts";
import "./lesson.css";

interface LessonPlaceProps {
	readonly client: EngineClient;
	readonly lesson: Lesson;
	readonly library: Library;
	/** Back to the main chat, once the lesson is finished. */
	readonly onDone: () => void;
	/** The tutor's model reads pictures, so the pad offers handwriting. */
	readonly seesImages?: boolean | undefined;
}

/** The whole world first, then a glide to today's idea and why it is next; any key or click skips it. */
function LessonOpening({
	lesson,
	library,
	onDone,
}: {
	lesson: Lesson;
	library: Library;
	onDone: () => void;
}) {
	const model = useMemo(
		() => mapModel(library, lesson.idea),
		[library, lesson.idea],
	);
	const idea = library.units.find((u) => u.id === lesson.idea);
	// Today's idea among its neighbours: what it builds on and what builds on it.
	const neighbours = useMemo(() => {
		const next = library.units
			.filter((u) => u.needs.includes(lesson.idea))
			.map((u) => u.id);
		return [lesson.idea, ...(idea?.needs ?? []), ...next];
	}, [library.units, lesson.idea, idea]);
	const story = useMemo(() => new Set(neighbours), [neighbours]);
	// 0: the world; 1: gliding in; 2: the caption; 3: leaving; 4: gone.
	const stage = useStage([500, 1500, 4200, 4700]);
	// Spike: with ?leave-on-end the opening unmounts when its leaving transition really ends.
	const leaveOnEnd = new URLSearchParams(location.search).has("leave-on-end");
	useEffect(() => {
		if (stage >= 4 && !leaveOnEnd) {
			onDone();
		}
	}, [stage, onDone, leaveOnEnd]);
	useEffect(() => {
		const skip = () => onDone();
		globalThis.addEventListener("keydown", skip);
		return () => globalThis.removeEventListener("keydown", skip);
	}, [onDone]);

	return (
		// biome-ignore lint/a11y/useKeyWithClickEvents lint/a11y/noStaticElementInteractions lint/a11y/noNoninteractiveElementInteractions: a click anywhere skips the intro, and any key does too through the window listener above
		<div
			className="lesson-overlay"
			data-leaving={stage >= 3 || undefined}
			onClick={onDone}
			onTransitionEnd={(event) => {
				if (
					leaveOnEnd &&
					stage >= 3 &&
					event.target === event.currentTarget &&
					event.propertyName === "opacity"
				) {
					onDone();
				}
			}}
		>
			<WorldMap
				model={model}
				knowledge={library.knowledge}
				look={stage >= 1 ? neighbours : "all"}
				glide={1300}
				focus={lesson.idea}
				story={story}
				label={`Your map, zooming in on today's idea: ${idea?.title ?? lesson.title}`}
			/>
			<div className="lesson-caption" data-shown={stage >= 2 || undefined}>
				<span className="kick">Today</span>
				<strong className="lesson-caption-title">{lesson.title}</strong>
				<span className="lesson-caption-why">{lesson.why}</span>
			</div>
		</div>
	);
}

/**
 * The end of a lesson, the biggest moment in the app: close on what was learned, light it up
 * one idea at a time, then pull out to the whole world so the learner sees it in its place.
 */
function MapMoment({
	lesson,
	library,
	onDone,
}: {
	lesson: Lesson;
	library: Library;
	onDone: () => void;
}) {
	const learned =
		lesson.status.kind === "finished" ? lesson.status.learned : [];
	const summary =
		lesson.status.kind === "finished" ? lesson.status.summary : "";
	const model = useMemo(
		() => mapModel(library, lesson.idea),
		[library, lesson.idea],
	);
	const close = useMemo(
		() => (learned.length > 0 ? learned : [lesson.idea]),
		[learned, lesson.idea],
	);
	const story = useMemo(
		() => new Set([lesson.idea, ...learned]),
		[lesson.idea, learned],
	);
	const lightAt = learned.map((_, index) => 700 + index * 420);
	const pullOut = (lightAt.at(-1) ?? 700) + 1100;
	const stage = useStage([...lightAt, pullOut, pullOut + 1500]);
	const litCount = Math.min(stage, learned.length);
	const lit = useMemo(
		() => new Set(learned.slice(0, litCount)),
		[learned, litCount],
	);
	const before = useMemo(
		() => new Set(learned.slice(litCount)),
		[learned, litCount],
	);
	const pulledOut = stage > learned.length;
	const settled = stage > learned.length + 1;
	// Each idea lighting climbs a note; the panel landing is the big one.
	useJuiceRun(litCount, "medium");
	useEffect(() => {
		if (settled) {
			juice.fire("big");
		}
	}, [settled]);
	// The map keeps the panel's height free below it, so no idea ever sits under the panel.
	const panel = useRef<HTMLDivElement>(null);
	const [panelRoom, setPanelRoom] = useState<number | undefined>();
	useLayoutEffect(() => {
		const element = panel.current;
		if (!element) {
			return;
		}
		const measure = () =>
			setPanelRoom(
				element.offsetHeight +
					Number.parseFloat(getComputedStyle(element).marginBottom),
			);
		measure();
		const observer = new ResizeObserver(measure);
		observer.observe(element);
		return () => observer.disconnect();
	}, []);

	return (
		<div
			className="lesson-overlay lesson-moment"
			style={
				panelRoom === undefined
					? undefined
					: ({ "--panel-room": `${panelRoom}px` } as React.CSSProperties)
			}
		>
			<WorldMap
				model={model}
				knowledge={library.knowledge}
				look={pulledOut ? "all" : close}
				glide={1500}
				explore={true}
				around={close}
				lit={lit}
				before={before}
				story={story}
				label={`Your map: ${learned.length} ideas from this lesson are yours now`}
			/>
			<div
				ref={panel}
				className="lesson-moment-panel"
				data-shown={settled || undefined}
			>
				{settled && juice.size("big") === "big" && <Burst size="big" />}
				<span className="kick">Lesson done</span>
				<strong className="lesson-moment-title">
					{learned.length === 1
						? "One more idea is yours"
						: `${learned.length} more ideas are yours`}
				</strong>
				<span className="lesson-moment-summary">{summary}</span>
				<button
					className="press-button"
					type="button"
					onClick={onDone}
					disabled={!settled}
				>
					Back to chat
				</button>
			</div>
		</div>
	);
}

/**
 * A lesson: its own place. It opens on the map, zooming from the whole world to today's idea,
 * then the conversation takes over. When the tutor finishes it, the map takes the whole
 * window and what was learned lights up.
 */
export function LessonPlace({
	client,
	lesson,
	library,
	onDone,
	seesImages,
}: LessonPlaceProps) {
	const [intro, setIntro] = useState(true);
	const finished = lesson.status.kind === "finished";
	return (
		<div className="lesson place" data-place="lesson">
			<header className="lesson-bar" data-tauri-drag-region={true}>
				{!finished && (
					<button
						className="lesson-stop"
						type="button"
						onClick={() =>
							client.send({ type: "stop-lesson", lesson: lesson.id })
						}
					>
						Stop
					</button>
				)}
				<span className="lesson-bar-title" data-tauri-drag-region={true}>
					<span className="lesson-bar-kick">Lesson</span>
					{lesson.title}
				</span>
				<span className="lesson-bar-time">about {lesson.minutes} min</span>
			</header>
			<ConversationPane
				client={client}
				conversationId={lesson.conversation}
				library={library}
				seesImages={seesImages}
			/>
			{intro && !finished && (
				<LessonOpening
					lesson={lesson}
					library={library}
					onDone={() => setIntro(false)}
				/>
			)}
			{finished && (
				<MapMoment lesson={lesson} library={library} onDone={onDone} />
			)}
		</div>
	);
}
