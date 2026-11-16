import { useRef, useState } from "react";
import {
	inkLimits,
	padChange,
	type Drawing,
	type Pad,
} from "@flawlezz/protocol";
import { readDraft, saveDraft } from "./drafts.ts";
import { drawingPng, type Stroke } from "./ink.ts";
import { InkCanvas, type InkTool } from "./InkCanvas.tsx";
import { TypedLines, type Line } from "./TypedLines.tsx";
import { lastSent, padLines, type PadSend } from "./workspace.ts";
import "./pad.css";

interface PadViewProps {
	readonly pad: Pad;
	readonly draftKey: string;
	/** What was sent from this showing, oldest first. */
	readonly sends: readonly PadSend[];
	/** Sends the working; false when the engine refused (the reason shows in the chat). */
	readonly onSend?: ((sending: PadSending) => Promise<boolean>) | undefined;
	/** The tutor is replying: Send waits, since it asks for a reply. */
	readonly replying: boolean;
	/** An earlier chat: the working as it was sent. */
	readonly readOnly?: boolean;
	/** The tutor's model reads pictures, so handwriting can go to it. */
	readonly canWrite: boolean;
}

interface Draft {
	readonly lines: readonly string[];
	readonly strokes: readonly Stroke[];
}

const pens: readonly unknown[] = [
	"ink",
	"accent",
	"marker",
] satisfies Stroke["pen"][];

const isStroke = (value: unknown): value is Stroke =>
	value !== null &&
	typeof value === "object" &&
	"pen" in value &&
	"points" in value &&
	pens.includes(value.pen) &&
	Array.isArray(value.points) &&
	value.points.every((n) => typeof n === "number");

const isDraft = (saved: unknown): saved is Draft =>
	saved !== null &&
	typeof saved === "object" &&
	"lines" in saved &&
	"strokes" in saved &&
	Array.isArray(saved.lines) &&
	saved.lines.every((line) => typeof line === "string") &&
	Array.isArray(saved.strokes) &&
	saved.strokes.every(isStroke);

/** Only the handwriting needs a picture, made when `picture` asks for one; none without strokes. */
async function handwritingOf(
	strokes: readonly Stroke[],
	picture: boolean,
): Promise<PadSending["handwriting"]> {
	if (strokes.length === 0) {
		return undefined;
	}
	return {
		drawing: { strokes },
		...(picture ? { png: await drawingPng({ strokes }) } : {}),
	};
}

/** Type or Write, with a dot on the other one when it holds work. */
function ModeTabs({
	mode,
	onMode,
	typed,
	drawn,
}: {
	mode: "type" | "write";
	onMode: (mode: "type" | "write") => void;
	typed: boolean;
	drawn: boolean;
}) {
	return (
		<div className="pad-modes" role="tablist" aria-label="How to write">
			{(["type", "write"] as const).map((each) => (
				<button
					key={each}
					type="button"
					role="tab"
					className="pad-mode"
					aria-selected={mode === each}
					onClick={() => onMode(each)}
				>
					{each === "type" ? "Type" : "Write"}
					{mode !== each && (each === "type" ? typed : drawn) ? (
						<span className="pad-mode-dot" role="img" aria-label="has work" />
					) : null}
				</button>
			))}
		</div>
	);
}

/** The writing tools: pen, marker, eraser and lasso, the pen's colour, undo, redo and clear. */
function PadTools({
	tool,
	onTool,
	color,
	onColor,
	canUndo,
	canRedo,
	canClear,
	onUndo,
	onRedo,
	onClear,
}: {
	tool: InkTool;
	onTool: (tool: InkTool) => void;
	color: "ink" | "accent";
	onColor: (color: "ink" | "accent") => void;
	canUndo: boolean;
	canRedo: boolean;
	canClear: boolean;
	onUndo: () => void;
	onRedo: () => void;
	onClear: () => void;
}) {
	return (
		<div className="pad-tools" role="toolbar" aria-label="Writing tools">
			{tools.map(({ tool: each, name, glyph: Glyph }) => (
				<button
					key={each}
					type="button"
					className="pad-tool"
					aria-pressed={tool === each}
					aria-label={name}
					title={name}
					onClick={() => onTool(each)}
				>
					<Glyph />
				</button>
			))}
			{tool === "pen" && (
				<span className="pad-colors" role="radiogroup" aria-label="Pen colour">
					{(["ink", "accent"] as const).map((each) => (
						// biome-ignore lint/a11y/useSemanticElements: a colour swatch button; a native radio input would change how WebKit focuses and picks it
						<button
							key={each}
							type="button"
							role="radio"
							className="pad-color"
							data-color={each}
							aria-checked={color === each}
							aria-label={each === "ink" ? "Ink" : "Accent"}
							title={each === "ink" ? "Ink" : "Accent"}
							onClick={() => onColor(each)}
						/>
					))}
				</span>
			)}
			<span className="pad-tools-gap" />
			<button
				type="button"
				className="pad-tool"
				disabled={!canUndo}
				onClick={onUndo}
				aria-label="Undo"
				title="Undo (Cmd Z, or tap with two fingers)"
			>
				<UndoGlyph />
			</button>
			<button
				type="button"
				className="pad-tool"
				disabled={!canRedo}
				onClick={onRedo}
				aria-label="Redo"
				title="Redo (Cmd Shift Z, or tap with three fingers)"
			>
				<RedoGlyph />
			</button>
			<button
				type="button"
				className="pad-tool"
				disabled={!canClear}
				onClick={onClear}
				aria-label="Clear the page"
				title="Clear the page"
			>
				<ClearGlyph />
			</button>
		</div>
	);
}

/** The line under the pad: whether it was sent, what went wrong, or a hint for the mode. */
function PadStatus({
	readOnly,
	everSent,
	sent,
	problem,
	mode,
	canWrite,
	full,
}: {
	readOnly: boolean;
	everSent: boolean;
	sent: boolean;
	problem: string | undefined;
	mode: "type" | "write";
	canWrite: boolean;
	full: boolean;
}) {
	if (readOnly) {
		return everSent ? "Sent to the tutor." : "Not sent.";
	}
	if (sent) {
		return (
			<>
				<svg viewBox="0 0 16 16" aria-hidden={true}>
					<path d="M3.5 8.5l3 3 6-7" />
				</svg>
				Sent. The tutor answers in the chat.
			</>
		);
	}
	if (problem) {
		return problem;
	}
	if (mode === "type") {
		return "One step per line. Enter starts the next.";
	}
	if (!canWrite) {
		return "This tutor's model can't see handwriting. It is told when the page changes, so type what matters.";
	}
	if (full) {
		return "The page is full. Send it, or erase some ink.";
	}
	return "Scribble over ink to cross it out. Rest the pen to draw straight.";
}

const tools: readonly {
	tool: InkTool;
	name: string;
	glyph: () => React.JSX.Element;
}[] = [
	{ tool: "pen", name: "Pen", glyph: PenGlyph },
	{ tool: "marker", name: "Marker", glyph: MarkerGlyph },
	{ tool: "eraser", name: "Eraser", glyph: EraserGlyph },
	{
		tool: "lasso",
		name: "Lasso: circle ink to move or delete it",
		glyph: LassoGlyph,
	},
];

function PenGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M3 13l1-3.5L11 2.5a1.4 1.4 0 012 2L6 11.5z" />
		</svg>
	);
}

function MarkerGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M4.5 10.5l6-6.5 2.5 2.5-6.5 6zM4.5 10.5L3 13.5h3.5M9 5.5l2.5 2.5" />
		</svg>
	);
}

function EraserGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M7 13.5h6.5M3 9.5l6-6 4 4-5.5 5.5H6zM5.5 7l3.5 3.5" />
		</svg>
	);
}

function LassoGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path
				d="M5.5 11.2C3.4 10.5 2 9 2 7.2 2 4.6 4.7 2.5 8 2.5s6 2.1 6 4.7-2.7 4.7-6 4.7c-.6 0-1.1 0-1.6-.1M5.5 11.2c-.5.9-.4 2 .5 2.3"
				strokeDasharray="2.2 1.6"
			/>
		</svg>
	);
}

function UndoGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M5 4L2 7l3 3M2.5 7H10a3.5 3.5 0 010 7H8" />
		</svg>
	);
}

function RedoGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M11 4l3 3-3 3M13.5 7H6a3.5 3.5 0 000 7h2" />
		</svg>
	);
}

function ClearGlyph() {
	return (
		<svg viewBox="0 0 16 16" aria-hidden={true}>
			<path d="M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 8.5h5.6l.7-8.5" />
		</svg>
	);
}

/** The pad: the learner works something out in typed formula lines, by hand, or both, and sends it to the tutor. */
export function PadView({
	pad,
	draftKey,
	sends,
	onSend,
	replying,
	readOnly = false,
	canWrite,
}: PadViewProps) {
	const nextKey = useRef(0);
	const line = (latex: string): Line => ({ key: nextKey.current++, latex });
	const [start] = useState(() => {
		const saved = readOnly ? undefined : readDraft(draftKey, isDraft);
		return {
			lines: padLines(pad, sends, saved?.lines),
			strokes: saved?.strokes ?? lastSent(sends)?.drawing?.strokes ?? [],
		};
	});
	const [lines, setLines] = useState<readonly Line[]>(() =>
		start.lines.map(line),
	);
	const [strokes, setStrokes] = useState<readonly Stroke[]>(start.strokes);
	const [history, setHistory] = useState<{
		readonly back: readonly (readonly Stroke[])[];
		readonly forward: readonly (readonly Stroke[])[];
	}>({ back: [], forward: [] });
	const writable = canWrite || strokes.length > 0;
	const [mode, setMode] = useState<"type" | "write">(() =>
		start.strokes.length > 0 && start.lines.every((l) => l.trim() === "")
			? "write"
			: "type",
	);
	const [tool, setTool] = useState<InkTool>("pen");
	const [color, setColor] = useState<"ink" | "accent">("ink");
	const [sending, setSending] = useState(false);
	const [problem, setProblem] = useState<string | undefined>(undefined);

	const save = (next: {
		lines?: readonly Line[];
		strokes?: readonly Stroke[];
	}) =>
		saveDraft(draftKey, {
			lines: (next.lines ?? lines).map((l) => l.latex),
			strokes: next.strokes ?? strokes,
		});
	const changeLines = (next: readonly Line[]) => {
		setLines(next);
		save({ lines: next });
	};
	const changeStrokes = (next: readonly Stroke[]) => {
		setHistory(({ back }) => ({
			back: [...back.slice(-50), strokes],
			forward: [],
		}));
		setStrokes(next);
		save({ strokes: next });
	};
	const restore = (to: readonly Stroke[], next: typeof history) => {
		setHistory(next);
		setStrokes(to);
		save({ strokes: to });
	};
	const stepBack = () => {
		const previous = history.back.at(-1);
		if (previous) {
			restore(previous, {
				back: history.back.slice(0, -1),
				forward: [...history.forward, strokes],
			});
		}
	};
	const stepForward = () => {
		const next = history.forward.at(-1);
		if (next) {
			restore(next, {
				back: [...history.back, strokes],
				forward: history.forward.slice(0, -1),
			});
		}
	};

	const written = lines.map((l) => l.latex.trim()).filter(Boolean);
	const before = lastSent(sends);
	const full = strokes.length >= inkLimits.strokes;
	const change = padChange(before, {
		lines: written,
		...(strokes.length > 0 ? { drawing: { strokes } } : {}),
	});
	const changed = change.lines || change.drawing;
	const sent = before !== undefined && !changed;
	const canSend =
		!readOnly &&
		onSend !== undefined &&
		!replying &&
		!sending &&
		changed &&
		(written.length > 0 || strokes.length > 0);

	const send = async () => {
		if (!canSend) {
			return;
		}
		setSending(true);
		setProblem(undefined);
		try {
			// A send is the whole pad. Only new handwriting needs a picture, and only a tutor that sees pictures can use one.
			const handwriting = await handwritingOf(
				strokes,
				change.drawing && canWrite,
			);
			if (
				await onSend({
					lines: written,
					...(handwriting ? { handwriting } : {}),
				})
			) {
				saveDraft(draftKey, null);
			}
		} catch (error) {
			setProblem(
				`The handwriting could not be made into a picture: ${error instanceof Error ? error.message : String(error)}`,
			);
		} finally {
			setSending(false);
		}
	};

	const keys = (event: React.KeyboardEvent) => {
		if (event.key === "Enter" && event.metaKey) {
			send();
		} else if (
			mode === "write" &&
			event.key.toLowerCase() === "z" &&
			(event.metaKey || event.ctrlKey)
		) {
			event.preventDefault();
			if (event.shiftKey) {
				stepForward();
			} else {
				stepBack();
			}
		}
	};

	return (
		// biome-ignore lint/a11y/noStaticElementInteractions lint/a11y/noNoninteractiveElementInteractions: send and undo keys bubble up from the fields and the canvas inside; the pad itself never takes focus
		<div className="pad" data-mode={mode} onKeyDown={keys}>
			{writable ? (
				<ModeTabs
					mode={mode}
					onMode={setMode}
					typed={written.length > 0}
					drawn={strokes.length > 0}
				/>
			) : null}
			{mode === "type" ? (
				<TypedLines
					lines={lines}
					onChange={changeLines}
					newLine={() => line("")}
					readOnly={readOnly}
				/>
			) : (
				<>
					<InkCanvas
						strokes={strokes}
						onChange={changeStrokes}
						tool={tool}
						color={color}
						readOnly={readOnly}
						canAdd={!full}
						label={
							strokes.length > 0 ? "Your handwriting" : "A page to write on"
						}
						onUndo={stepBack}
						onRedo={stepForward}
					/>
					{!readOnly && (
						<PadTools
							tool={tool}
							onTool={setTool}
							color={color}
							onColor={setColor}
							canUndo={history.back.length > 0}
							canRedo={history.forward.length > 0}
							canClear={strokes.length > 0}
							onUndo={stepBack}
							onRedo={stepForward}
							onClear={() => changeStrokes([])}
						/>
					)}
				</>
			)}
			<div className="pad-foot">
				<p className="pad-status" aria-live="polite">
					<PadStatus
						readOnly={readOnly}
						everSent={sends.length > 0}
						sent={sent}
						problem={problem}
						mode={mode}
						canWrite={canWrite}
						full={full}
					/>
				</p>
				{!readOnly && (
					<button
						type="button"
						className="press-button pad-send"
						disabled={!canSend}
						onClick={() => send()}
						title="Send (Cmd Enter)"
					>
						Send
					</button>
				)}
			</div>
		</div>
	);
}

/** What Send takes: the whole pad, its typed lines and its handwriting with the picture the tutor sees. */
export interface PadSending {
	readonly lines: readonly string[];
	readonly handwriting?: { readonly drawing: Drawing; readonly png?: string };
}
