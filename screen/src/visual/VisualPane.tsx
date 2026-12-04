import type { Library, SceneVisual, VisualPart } from "@flawlezz/protocol";
import font from "@fontsource-variable/lexend/files/lexend-latin-wght-normal.woff2?inline";
import { invoke, isTauri } from "@tauri-apps/api/core";
import type { ComponentProps } from "react";
import { useEffect, useMemo, useRef, useState } from "react";
import { MapView } from "../map/MapView.tsx";
import { PadView } from "../workspace/PadView.tsx";
import { WorkspaceView } from "../workspace/WorkspaceView.tsx";
import { currentTheme, visualDocument } from "./frame.ts";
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

let host: Promise<string> | undefined;

/**
 * Where a visual's frame loads its host page (screen/public/visual-frame.html). The app's policy
 * forbids inline scripts and a srcdoc frame would inherit it, so the shell serves the page on its
 * own scheme, under the page's own policy, and says where; in a browser it sits beside the screen.
 */
function frameHost(): Promise<string> {
	host ??= isTauri()
		? invoke<string>("visual_frame_address")
		: Promise.resolve("/visual-frame.html");
	return host;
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
	const [src, setSrc] = useState<string>();
	const latest = useRef({ onProblem, document });
	latest.current = { onProblem, document };

	useEffect(() => {
		const listen = (event: MessageEvent) => {
			const source = frame.current?.contentWindow;
			if (!source || event.source !== source) {
				return;
			}
			const data: unknown = event.data;
			if (!data || typeof data !== "object" || !("kit" in data)) {
				return;
			}
			if (data.kit === "ready") {
				// The frame's origin is opaque (sandboxed), so it can only be addressed as "*";
				// the source check above makes sure this is the frame's own window.
				source.postMessage({ visual: latest.current.document }, "*");
			}
			if (data.kit === "error" && "message" in data) {
				latest.current.onProblem(String(data.message));
			}
		};
		window.addEventListener("message", listen);
		frameHost().then(setSrc, (error: unknown) =>
			latest.current.onProblem(`The visual's frame has no address: ${error}`),
		);
		return () => window.removeEventListener("message", listen);
	}, []);

	return (
		<iframe
			key={visual.code}
			ref={frame}
			className="visual-frame"
			title={visual.title}
			sandbox="allow-scripts"
			src={src}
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
