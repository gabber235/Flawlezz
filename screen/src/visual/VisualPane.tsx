import type { Library, SceneVisual, VisualPart } from "@flawlezz/protocol";
import font from "@fontsource-variable/lexend/files/lexend-latin-wght-normal.woff2?inline";
import { convertFileSrc, isTauri } from "@tauri-apps/api/core";
import type { ComponentProps } from "react";
import { useLayoutEffect, useMemo, useRef } from "react";
import { MapView } from "../map/MapView.tsx";
import { PadView } from "../workspace/PadView.tsx";
import { WorkspaceView } from "../workspace/WorkspaceView.tsx";
import {
	answerFrame,
	currentTheme,
	frameHost,
	visualDocument,
} from "./frame.ts";
import kit from "./kit.js?raw";
import "./visual.css";

interface VisualPaneProps {
	readonly visual: VisualPart;
	/** For a map: the ideas and where the learner stands. */
	readonly library: Library;
	readonly onClose: () => void;
	/** The scene threw or could not be drawn. */
	readonly onProblem: (problem: string) => void;
	/** For a workspace: its runs and how to start one. */
	readonly workspace: Omit<ComponentProps<typeof WorkspaceView>, "workspace">;
	/** For a pad: what was sent and how to send. */
	readonly pad: Omit<ComponentProps<typeof PadView>, "pad">;
}

/**
 * The tutor's scene runs in a sandboxed frame with no network and no way into the app. The frame
 * loads its host page, says it is ready, and gets the scene's document; only that and error
 * reports come back out.
 */
function SceneFrame({
	visual,
	onProblem,
}: {
	visual: SceneVisual;
	onProblem: (problem: string) => void;
}) {
	const frame = useRef<HTMLIFrameElement>(null);
	const document = useMemo(
		() =>
			visualDocument({ code: visual.code, kit, theme: currentTheme(), font }),
		[visual.code],
	);
	const scene = useRef({ document, onProblem });
	scene.current = { document, onProblem };

	// A layout effect runs in the same task that puts the iframe in the page, before its host page
	// can load and say it is ready, so that message always finds the answer listening. A passive
	// effect may run later, after the message was sent to nobody, which left the frame blank.
	useLayoutEffect(() => answerFrame(globalThis, frame, scene), []);

	return (
		<iframe
			key={visual.code}
			ref={frame}
			className="visual-frame"
			title={visual.title}
			sandbox="allow-scripts"
			src={frameHost(isTauri() ? convertFileSrc : undefined)}
		/>
	);
}

/** The small picture on a visual's card, by its kind. */
const cardGlyphs: Record<VisualKind, React.JSX.Element> = {
	map: (
		<svg aria-hidden="true" viewBox="0 0 20 20">
			<circle cx="4" cy="14" r="2.5" />
			<circle cx="10" cy="6" r="2.5" />
			<circle cx="16" cy="12" r="2.5" />
		</svg>
	),
	pad: (
		<svg aria-hidden="true" viewBox="0 0 20 20" className="visual-card-code">
			<path d="M3 6h3l3 9 3-12h5M11 9l5 5M16 9l-5 5" />
		</svg>
	),
	workspace: (
		<svg aria-hidden="true" viewBox="0 0 20 20" className="visual-card-code">
			<path d="M7 5L2 10l5 5M13 5l5 5-5 5" />
		</svg>
	),
	scene: (
		<svg aria-hidden="true" viewBox="0 0 20 20">
			<rect x="2" y="11" width="4" height="7" rx="1" />
			<rect x="8" y="6" width="4" height="12" rx="1" />
			<rect x="14" y="2" width="4" height="16" rx="1" />
		</svg>
	),
};

/** A visual beside the chat (under it on a phone): the tutor's scene, or the learner's map. */
export function VisualPane({
	visual,
	library,
	onClose,
	onProblem,
	workspace,
	pad,
}: VisualPaneProps) {
	const body = () => {
		if (visual.map) {
			return <MapView focus={visual.map.focus} library={library} />;
		}
		if (visual.workspace) {
			return <WorkspaceView workspace={visual.workspace} {...workspace} />;
		}
		if (visual.pad) {
			return <PadView pad={visual.pad} {...pad} />;
		}
		return <SceneFrame visual={visual} onProblem={onProblem} />;
	};
	return (
		<aside
			className="visual-pane"
			data-kind={visualKind(visual)}
			aria-label={visual.title}
		>
			<header className="visual-pane-bar">
				<span className="visual-pane-title">{visual.title}</span>
				<button
					className="visual-pane-close"
					type="button"
					onClick={onClose}
					aria-label="Put the visual away"
				>
					<svg viewBox="0 0 12 12" aria-hidden={true}>
						<path d="M2 2l8 8M10 2l-8 8" />
					</svg>
				</button>
			</header>
			{body()}
		</aside>
	);
}

export type VisualKind = "scene" | "map" | "workspace" | "pad";

export function visualKind(visual: VisualPart): VisualKind {
	if (visual.map) {
		return "map";
	}
	if (visual.workspace) {
		return "workspace";
	}
	return visual.pad ? "pad" : "scene";
}

export function VisualCard({
	title,
	kind,
	showing,
	onShow,
}: {
	title: string;
	kind: VisualKind;
	showing: boolean;
	onShow: () => void;
}) {
	return (
		<button
			className="visual-card"
			type="button"
			data-showing={showing || undefined}
			onClick={onShow}
			disabled={showing}
		>
			<span className="visual-card-glyph" aria-hidden={true}>
				{cardGlyphs[kind]}
			</span>
			<span className="visual-card-title">{title}</span>
			<span className="visual-card-state">
				{showing ? "Showing" : "Show again"}
			</span>
		</button>
	);
}
