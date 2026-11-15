import { useEffect, useLayoutEffect, useRef, useState } from "react";
import type { Library, UnitId } from "@flawlezz/protocol";
import type { Box, Link, PlacedUnit, World } from "./world.ts";
import { frame, panBy, scaleOf, zoomAt, type Size } from "./frame.ts";
import "./map.css";

interface WorldMapProps {
  readonly world: World;
  readonly knowledge: Library["knowledge"];
  /** Where the camera looks; it glides there over `glide` milliseconds. */
  readonly camera: Box;
  readonly glide?: number;
  /**
   * A map to look around in: it never frames the camera smaller than its labels read, showing
   * a readable part centred on `around` instead, and the learner drags, scrolls, pinches, or
   * uses the arrow and plus and minus keys to move and zoom.
   */
  readonly explore?: boolean;
  /** What stays in view when the camera cannot show all of itself readably; the camera by default. */
  readonly around?: Box;
  /** Today's idea: ringed and gently pulsing. */
  readonly focus?: UnitId;
  /** Ideas that just became the learner's: they light up, with a burst. */
  readonly lit?: ReadonlySet<UnitId>;
  /** Ideas drawn as not known yet, whatever the knowledge says, until they light up. */
  readonly before?: ReadonlySet<UnitId>;
  readonly label: string;
}

/**
 * The learner's world: an island per topic, an idea per dot, coloured by where they stand.
 * Drawn in map units and framed by the camera, so zooming is one smooth change of view.
 * Meaning never lives only in colour: every dot has its state in its accessible name.
 */
export function WorldMap({ world, knowledge, camera, glide = 0, explore, around, focus, lit, before, label }: WorldMapProps) {
  const svg = useRef<SVGSVGElement>(null);
  const size = useDrawingSize(svg, explore);
  const target = explore && size ? frame(camera, size, world.bounds, around) : camera;
  const cameraKey = `${camera.x} ${camera.y} ${camera.w} ${camera.h}`;
  const glided = useCamera(target, glide, cameraKey);
  // Where the learner moved to; a new camera takes the view back.
  const [own, setOwn] = useState<Box>();
  useEffect(() => setOwn(undefined), [cameraKey]);
  const view = own ?? glided;
  useLook(svg, explore && size ? { view, size, world: world.bounds, setView: setOwn } : undefined);
  // Zoom around the middle of what shows; a factor of zero reaches the whole world.
  const zoom = (factor: number) => size && setOwn(zoomAt(view, factor, { x: view.x + view.w / 2, y: view.y + view.h / 2 }, size, world.bounds));

  return (
    <>
      <svg
        ref={svg}
        className="world-map"
        data-explore={explore || undefined}
        viewBox={`${view.x} ${view.y} ${view.w} ${view.h}`}
        preserveAspectRatio="xMidYMid meet"
        role="img"
        aria-label={explore ? `${label}. Drag, or use the arrow keys, to look around; plus and minus zoom.` : label}
        tabIndex={explore ? 0 : undefined}
      >
        {world.islands.map((island) => (
          <g key={island.topic} className="island" data-main={island.main || undefined}>
            <rect className="island-shore" x={island.box.x} y={island.box.y + 8} width={island.box.w} height={island.box.h} rx={Math.min(48, island.box.h / 2)} />
            <rect className="island-land" x={island.box.x} y={island.box.y} width={island.box.w} height={island.box.h} rx={Math.min(48, island.box.h / 2)} />
            <text className="island-name" x={island.box.x + 26} y={island.box.y + 30}>
              {island.topic.toUpperCase()}
            </text>
          </g>
        ))}
        {world.links.map((link) => (
          <path key={`${link.from.unit.id}-${link.to.unit.id}`} className="map-link" data-across={link.across || undefined} data-lit={lit?.has(link.to.unit.id) || undefined} d={curve(link)} />
        ))}
        {world.islands.flatMap((island) =>
          island.units.map((placed) => <Dot key={placed.unit.id} placed={placed} state={stateOf(placed.unit.id, knowledge, lit, before)} focus={placed.unit.id === focus} />),
        )}
      </svg>
      {explore && (
        <div className="map-zoom" role="group" aria-label="Zoom the map">
          <button type="button" onClick={() => zoom(1.4)} aria-label="Zoom in">
            <svg viewBox="0 0 12 12" aria-hidden>
              <path d="M6 2v8M2 6h8" />
            </svg>
          </button>
          <button type="button" onClick={() => zoom(1 / 1.4)} aria-label="Zoom out">
            <svg viewBox="0 0 12 12" aria-hidden>
              <path d="M2 6h8" />
            </svg>
          </button>
          <button type="button" onClick={() => zoom(0)} aria-label="Show the whole map">
            <svg viewBox="0 0 12 12" aria-hidden>
              <path d="M1.5 4.5v-3h3M7.5 1.5h3v3M10.5 7.5v3h-3M4.5 10.5h-3v-3" />
            </svg>
          </button>
        </div>
      )}
    </>
  );
}

type DotState = "knows" | "partly" | "not-yet" | "unknown" | "lit";

function stateOf(id: UnitId, knowledge: Library["knowledge"], lit?: ReadonlySet<UnitId>, before?: ReadonlySet<UnitId>): DotState {
  if (lit?.has(id)) return "lit";
  if (before?.has(id)) return "not-yet";
  return knowledge[id]?.state ?? "unknown";
}

const stateWords: Record<DotState, string> = { knows: "you know it", partly: "you partly know it", "not-yet": "not yet", unknown: "not explored yet", lit: "just learned" };

function Dot({ placed, state, focus }: { placed: PlacedUnit; state: DotState; focus: boolean }) {
  const lines = wrap(placed.unit.title, 20, 2);
  return (
    <g className="map-dot" data-state={state} data-focus={focus || undefined} transform={`translate(${placed.x} ${placed.y})`}>
      <title>{`${placed.unit.title}: ${stateWords[state]}`}</title>
      {focus && <circle className="map-dot-ring" r={24} />}
      {state === "lit" && (
        <g className="map-burst" aria-hidden>
          <circle className="map-burst-ring" r={16} />
          {Array.from({ length: 8 }, (_, index) => (
            <circle key={index} className="map-spark" r={3.5} style={{ "--angle": `${index * 45}deg` } as React.CSSProperties} />
          ))}
        </g>
      )}
      <circle className="map-dot-body" r={14} />
      <text className="map-dot-label" y={36}>
        {lines.map((line, index) => (
          <tspan key={index} x={0} dy={index === 0 ? 0 : 16}>
            {line}
          </tspan>
        ))}
      </text>
    </g>
  );
}

/**
 * A soft S curve from one dot to the next, leaving the dots themselves clear. A link that
 * skips columns arcs over the dots in between, so it never seems to pass through one.
 */
function curve({ from, to }: Link): string {
  const span = Math.abs(to.x - from.x);
  const dx = Math.max(40, span / 2);
  const lift = span > 240 ? Math.min(70, span * 0.16) : 0;
  return `M ${from.x + 16} ${from.y} C ${from.x + dx} ${from.y - lift}, ${to.x - dx} ${to.y - lift}, ${to.x - 16} ${to.y}`;
}

/** Breaks a title into at most `max` lines of about `width` characters, ending in an ellipsis when cut. */
export function wrap(text: string, width: number, max: number): string[] {
  const lines: string[] = [];
  let line = "";
  for (const word of text.split(/\s+/)) {
    if (line && (line + " " + word).length > width) {
      lines.push(line);
      line = word;
    } else line = line ? `${line} ${word}` : word;
  }
  if (line) lines.push(line);
  if (lines.length <= max) return lines;
  return [...lines.slice(0, max - 1), `${lines[max - 1]}…`];
}

/**
 * The view, gliding to `target` with an ease in and out when the camera (`cameraKey`) moves;
 * instant under reduced motion, and when only the drawing area changed size.
 */
function useCamera(target: Box, glide: number, cameraKey: string): Box {
  const [view, setView] = useState(target);
  const current = useRef(target);
  const lastCamera = useRef(cameraKey);
  const key = `${target.x} ${target.y} ${target.w} ${target.h}`;
  useEffect(() => {
    const from = current.current;
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    const moved = lastCamera.current !== cameraKey;
    lastCamera.current = cameraKey;
    if (glide <= 0 || reduced || !moved) {
      current.current = target;
      setView(target);
      return;
    }
    const start = performance.now();
    let frame = requestAnimationFrame(function step(now) {
      const t = Math.min(1, (now - start) / glide);
      const e = t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;
      const next = { x: mix(from.x, target.x, e), y: mix(from.y, target.y, e), w: mix(from.w, target.w, e), h: mix(from.h, target.h, e) };
      current.current = next;
      setView(next);
      if (t < 1) frame = requestAnimationFrame(step);
    });
    return () => cancelAnimationFrame(frame);
    // The key stands for the target's numbers, so a new but equal box does not restart the glide.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key, glide]);
  return view;
}

/** The drawing area inside the map's padding, followed as it resizes; only measured for a map to explore. */
function useDrawingSize(svg: React.RefObject<SVGSVGElement | null>, measure: boolean | undefined): Size | undefined {
  const [size, setSize] = useState<Size>();
  // Measured before the first paint, so the first frame is already readable.
  useLayoutEffect(() => {
    const element = svg.current;
    if (!measure || !element) return;
    const read = () => {
      const style = getComputedStyle(element);
      const w = element.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
      const h = element.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
      if (w > 0 && h > 0) setSize((old) => (old?.w === w && old.h === h ? old : { w, h }));
    };
    read();
    const observer = new ResizeObserver(read);
    observer.observe(element);
    return () => observer.disconnect();
  }, [svg, measure]);
  return size;
}

interface Look {
  readonly view: Box;
  readonly size: Size;
  readonly world: Box;
  readonly setView: (view: Box) => void;
}

/** Drag, scroll, pinch, and keys move and zoom the view. Absent `look`, the map only shows. */
function useLook(svg: React.RefObject<SVGSVGElement | null>, look: Look | undefined) {
  const latest = useRef(look);
  latest.current = look;
  const on = look !== undefined;
  useEffect(() => {
    const element = svg.current;
    if (!on || !element) return;
    // The map point under a place on screen.
    const pointAt = (clientX: number, clientY: number, { view, size }: Look) => {
      const rect = element.getBoundingClientRect();
      const style = getComputedStyle(element);
      const scale = scaleOf(view, size);
      return { x: view.x + (clientX - rect.left - parseFloat(style.paddingLeft)) / scale, y: view.y + (clientY - rect.top - parseFloat(style.paddingTop)) / scale };
    };
    let dragFrom: { x: number; y: number; view: Box; id: number } | undefined;
    const down = (event: globalThis.PointerEvent) => {
      const now = latest.current;
      if (!now || event.button !== 0) return;
      dragFrom = { x: event.clientX, y: event.clientY, view: now.view, id: event.pointerId };
      element.setPointerCapture(event.pointerId);
      element.dataset.dragging = "";
    };
    const move = (event: globalThis.PointerEvent) => {
      const now = latest.current;
      if (!now || !dragFrom || event.pointerId !== dragFrom.id) return;
      const scale = scaleOf(dragFrom.view, now.size);
      now.setView(panBy(dragFrom.view, (dragFrom.x - event.clientX) / scale, (dragFrom.y - event.clientY) / scale, now.size, now.world));
    };
    const up = (event: globalThis.PointerEvent) => {
      if (dragFrom?.id !== event.pointerId) return;
      dragFrom = undefined;
      delete element.dataset.dragging;
    };
    // A trackpad pinch arrives as a wheel with Ctrl held; a scroll moves the map.
    const wheel = (event: WheelEvent) => {
      const now = latest.current;
      if (!now) return;
      event.preventDefault();
      if (event.ctrlKey) now.setView(zoomAt(now.view, Math.exp(-event.deltaY * 0.01), pointAt(event.clientX, event.clientY, now), now.size, now.world));
      else {
        const scale = scaleOf(now.view, now.size);
        now.setView(panBy(now.view, event.deltaX / scale, event.deltaY / scale, now.size, now.world));
      }
    };
    // Safari reports a pinch as gesture events too.
    let pinchFrom: { view: Box; point: { x: number; y: number } } | undefined;
    const gestureStart = (event: Event) => {
      const now = latest.current;
      if (!now) return;
      event.preventDefault();
      const { clientX, clientY } = event as unknown as { clientX: number; clientY: number };
      pinchFrom = { view: now.view, point: pointAt(clientX, clientY, now) };
    };
    const gestureChange = (event: Event) => {
      const now = latest.current;
      if (!now || !pinchFrom) return;
      event.preventDefault();
      now.setView(zoomAt(pinchFrom.view, (event as unknown as { scale: number }).scale, pinchFrom.point, now.size, now.world));
    };
    const keys = (event: globalThis.KeyboardEvent) => {
      const now = latest.current;
      if (!now || event.metaKey || event.ctrlKey || event.altKey) return;
      const step = 80 / scaleOf(now.view, now.size);
      const pan = { ArrowLeft: [-step, 0], ArrowRight: [step, 0], ArrowUp: [0, -step], ArrowDown: [0, step] }[event.key];
      const middle = { x: now.view.x + now.view.w / 2, y: now.view.y + now.view.h / 2 };
      if (pan) now.setView(panBy(now.view, pan[0]!, pan[1]!, now.size, now.world));
      else if (event.key === "+" || event.key === "=") now.setView(zoomAt(now.view, 1.25, middle, now.size, now.world));
      else if (event.key === "-") now.setView(zoomAt(now.view, 0.8, middle, now.size, now.world));
      else return;
      event.preventDefault();
    };
    element.addEventListener("pointerdown", down);
    element.addEventListener("pointermove", move);
    element.addEventListener("pointerup", up);
    element.addEventListener("pointercancel", up);
    element.addEventListener("wheel", wheel, { passive: false });
    element.addEventListener("gesturestart", gestureStart);
    element.addEventListener("gesturechange", gestureChange);
    element.addEventListener("keydown", keys);
    return () => {
      element.removeEventListener("pointerdown", down);
      element.removeEventListener("pointermove", move);
      element.removeEventListener("pointerup", up);
      element.removeEventListener("pointercancel", up);
      element.removeEventListener("wheel", wheel);
      element.removeEventListener("gesturestart", gestureStart);
      element.removeEventListener("gesturechange", gestureChange);
      element.removeEventListener("keydown", keys);
    };
  }, [svg, on]);
}

const mix = (a: number, b: number, t: number) => a + (b - a) * t;
