import { useLayoutEffect } from "react";

/** A scene script can't end the script element it is placed in. */
const scriptSafe = (code: string) =>
	code.replace(/<\/(script)/gi, "<\\/$1").replace(/<!--/g, "<\\!--");

/** A visual frame's own window, as far as the app answers it. */
interface FrameWindow {
	postMessage: (message: unknown, targetOrigin: string) => void;
}

/**
 * Where a visual's frame loads its host page (screen/public/visual-frame.html). The app's policy
 * forbids inline scripts and a srcdoc frame would inherit it, so in the app the shell serves the
 * page on its own `visual` scheme, under the page's own policy, at the address Tauri's
 * `convertFileSrc` gives; in a browser the page sits beside the screen.
 */
export const frameHost = (
	convertFileSrc?: (path: string, protocol: string) => string,
): string =>
	convertFileSrc ? convertFileSrc("", "visual") : "/visual-frame.html";

/**
 * Answers a visual's frame (`frame`, the iframe) from `host` (the app's window) until the
 * returned function stops it: hands the frame the scene's current document once its host page
 * says it is ready, and passes a problem the scene reports to its current `onProblem`. Only
 * messages from the frame's own window count. The frame says it is ready only once, so start
 * answering no later than the frame enters the page (`useAnswerFrame` does).
 */
export function answerFrame(
	host: Pick<EventTarget, "addEventListener" | "removeEventListener">,
	frame: {
		readonly current: { readonly contentWindow: FrameWindow | null } | null;
	},
	scene: {
		readonly current: {
			readonly document: string;
			readonly onProblem: (problem: string) => void;
		};
	},
): () => void {
	const listen = (event: Event) => {
		const source = frame.current?.contentWindow;
		const { data, source: from } = event as MessageEvent;
		if (!source || from !== source) {
			return;
		}
		if (!data || typeof data !== "object" || !("kit" in data)) {
			return;
		}
		if (data.kit === "ready") {
			// The frame's origin is opaque (sandboxed), so it can only be addressed as "*"; the
			// source check above makes sure this is the frame's own window.
			source.postMessage({ visual: scene.current.document }, "*");
		}
		if (data.kit === "error" && "message" in data) {
			scene.current.onProblem(String(data.message));
		}
	};
	host.addEventListener("message", listen);
	return () => host.removeEventListener("message", listen);
}

/**
 * Answers a visual's frame (see `answerFrame`) for as long as the component lives. A layout
 * effect runs in the same task that puts the iframe in the page, before its host page can load
 * and say it is ready, so that message always finds the answer listening. A passive effect may
 * run later, after the message went to nobody, which left the frame blank.
 */
export function useAnswerFrame(
	frame: Parameters<typeof answerFrame>[1],
	scene: Parameters<typeof answerFrame>[2],
	host: Parameters<typeof answerFrame>[0] = globalThis,
): void {
	useLayoutEffect(() => answerFrame(host, frame, scene), [host, frame, scene]);
}

/**
 * The whole document for one visual's sandboxed frame: only the kit and the tutor's scene.
 * Errors are shown in the frame and reported to the app. The frame's host page
 * (screen/public/visual-frame.html) asks for it once loaded and writes it in, under the host
 * page's own policy: no network and no access to the app.
 */
export function visualDocument({
	code,
	kit,
	theme,
	font,
}: {
	code: string;
	kit: string;
	theme: VisualTheme;
	font?: string;
}): string {
	return `<!doctype html>
<html><head><meta charset="utf-8">
<style>
${font ? `@font-face { font-family: "Lexend Kit"; src: url(${font}) format("woff2"); font-weight: 100 900; }` : ""}
:root { color-scheme: light dark; }
html, body { margin: 0; height: 100%; background: transparent; color: ${theme.ink}; font: 15px/1.45 "Lexend Kit", system-ui, sans-serif; -webkit-font-smoothing: antialiased; }
#kit-root { height: 100%; display: flex; flex-direction: column; }
.kit { flex: 1; min-height: 0; display: flex; flex-direction: column; gap: 12px; padding: 4px 2px 8px; }
.kit-picture { flex: 1; min-height: 120px; width: 100%; font-family: inherit; overflow: visible; }
.kit-caption { margin: 0; min-height: 2.9em; color: ${theme.ink}; font-size: 15px; }
.kit-bar, .kit-params { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.kit-button, .kit-segment { font: inherit; font-size: 14px; border: 1.5px solid ${theme.line}; background: ${theme.panel}; color: ${theme.ink}; border-radius: 999px; padding: 5px 14px; cursor: pointer; box-shadow: 0 2px 0 ${theme.line}; transition: transform .12s, box-shadow .12s; }
.kit-button:active, .kit-segment:active { transform: translateY(2px); box-shadow: none; }
.kit-button:disabled { opacity: .4; cursor: default; }
.kit-next { background: ${theme.primary}; border-color: ${theme.primary}; color: white; box-shadow: 0 2px 0 color-mix(in srgb, ${theme.primary} 60%, black); }
.kit-counter { margin-left: auto; color: ${theme.soft}; font-size: 13px; }
.kit-param { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.kit-param-label { color: ${theme.soft}; font-size: 13px; }
.kit-param-value { min-width: 3em; font-weight: 600; }
.kit-segments { display: flex; gap: 6px; }
.kit-segment[aria-pressed="true"] { background: color-mix(in srgb, ${theme.primary} 18%, ${theme.panel}); border-color: ${theme.primary}; }
.kit-slider { accent-color: ${theme.primary}; width: 160px; }
.kit-handle { cursor: grab; touch-action: none; outline: none; }
.kit-dragging, .kit-dragging .kit-handle { cursor: grabbing; }
.kit-tap { cursor: pointer; outline: none; }
.kit-handle:focus-visible, .kit-tap:focus-visible { filter: drop-shadow(0 0 3px ${theme.primary}) drop-shadow(0 0 1px ${theme.primary}); }
.kit-hint { animation: kit-hint 2.4s ease-in-out 0.8s infinite; transform-box: fill-box; transform-origin: center; }
@keyframes kit-hint { 0%, 70%, 100% { scale: 1; } 80% { scale: 1.18; } 90% { scale: 0.96; } }
.kit-error { margin: auto; max-width: 30em; text-align: center; color: ${theme.soft}; }
button:focus-visible, input:focus-visible { outline: 2px solid ${theme.primary}; outline-offset: 2px; }
</style></head>
<body><div id="kit-root"></div>
<script>window.KIT_THEME = ${JSON.stringify(theme)};

const report = (message) => {
  parent.postMessage({ kit: "error", message: String(message).slice(0, 500) }, "*");
  const root = document.getElementById("kit-root");
  root.replaceChildren();
  const p = document.createElement("p");
  p.className = "kit-error";
  p.textContent = "This visual couldn't be drawn.";
  root.appendChild(p);
};
addEventListener("error", (event) => report(event.message));
addEventListener("unhandledrejection", (event) => report(event.reason));
</script>
<script>${scriptSafe(kit)}</script>
<script>try {
${scriptSafe(code)}
} catch (error) { report(error && error.message || error); }</script>
</body></html>`;
}

/** The colours a visual draws with, read from the app's theme so it matches light and dark. */
export type VisualTheme = Readonly<
	Record<
		| "bg"
		| "panel"
		| "ink"
		| "soft"
		| "line"
		| "primary"
		| "mint"
		| "coral"
		| "sun"
		| "grey",
		string
	>
>;

export function currentTheme(
	element: Element = document.documentElement,
): VisualTheme {
	const style = getComputedStyle(element);
	const read = (name: string) => style.getPropertyValue(`--${name}`).trim();
	return {
		bg: read("bg"),
		panel: read("panel"),
		ink: read("ink"),
		soft: read("soft"),
		line: read("line"),
		primary: read("primary"),
		mint: read("mint"),
		coral: read("coral"),
		sun: read("sun"),
		grey: read("grey"),
	};
}
