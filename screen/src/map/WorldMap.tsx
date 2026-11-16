import { useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { unitId, type Library, type UnitId } from "@flawlezz/protocol";
import { storyLinks, type Box, type Link, type PlacedUnit, type World } from "./world.ts";
import { frame, levelAt, panBy, readableScale, scaleOf, zoomAt, type Size } from "./frame.ts";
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
  /** The ideas this moment is about: the links between them are drawn. Other links show only for an idea the learner taps. */
  readonly story?: ReadonlySet<UnitId>;
  readonly label: string;
}

/**
 * The learner's world: islands of whole domains, each with regions of ideas, an idea per dot
 * coloured by where they stand. Drawn in map units and framed by the camera, so zooming is
 * one smooth change of view, and it shows one level at a time: ideas close up, each region
 * as one place further out, each island as one place from afar. Links stay hidden unless
 * they tell this moment's story or belong to the idea the learner tapped, so a big map
 * stays calm. Meaning never lives only in colour: every dot has its state in its accessible name.
 */
export function WorldMap({ world, knowledge, camera, glide = 0, explore, around, focus, lit, before, story, label }: WorldMapProps) {
  const svg = useRef<SVGSVGElement>(null);
  const size = useDrawingSize(svg);
  const target = explore && size ? frame(camera, size, world.bounds, around) : camera;
  const cameraKey = `${camera.x} ${camera.y} ${camera.w} ${camera.h}`;
  const glided = useCamera(target, glide, cameraKey);
  // Where the learner moved to; a new camera takes the view back.
  const [own, setOwn] = useState<Box>();
  useEffect(() => setOwn(undefined), [cameraKey]);
  const view = own ?? glided;
  const [picked, setPicked] = useState<UnitId>();
  useLook(svg, explore && size ? { view, size, world: world.bounds, setView: setOwn, pick: (id) => setPicked((old) => (id === old ? undefined : id)) } : undefined);
  // Zoom around the middle of what shows; a factor of zero reaches the whole world.
  const zoom = (factor: number) => size && setOwn(zoomAt(view, factor, { x: view.x + view.w / 2, y: view.y + view.h / 2 }, size, world.bounds));

  // Map units per CSS pixel, so names keep their size on screen at any zoom.
  const scale = size ? scaleOf(view, size) : readableScale;
  const level = levelAt(scale);
  const px = (pixels: number) => pixels / scale;
  const shown = useMemo(() => storyLinks(world, { story, picked }), [world, story, picked]);
  // Roads follow the same rule as links: only between the regions the shown links join.
  const storyRegions = useMemo(() => new Set(shown.filter((link) => link.across).flatMap((link) => [link.from.unit.region, link.to.unit.region])), [shown]);
  const known = (units: readonly PlacedUnit[]) => units.filter((placed) => stateOf(placed.unit.id, knowledge, lit, before) === "knows" || lit?.has(placed.unit.id)).length;

  return (
    <>
      <svg
        ref={svg}
        className="world-map"
        data-explore={explore || undefined}
        data-level={level}
        viewBox={`${view.x} ${view.y} ${view.w} ${view.h}`}
        preserveAspectRatio="xMidYMid meet"
        role="img"
        aria-label={explore ? `${label}. Drag, or use the arrow keys, to look around; plus and minus zoom. Tap an idea to see what it builds on.` : label}
        tabIndex={explore ? 0 : undefined}
      >
        {world.islands.map((island) => (
          <g key={island.name} className="island" data-main={island.main || undefined}>
            <rect className="island-shore" x={island.box.x} y={island.box.y + 8} width={island.box.w} height={island.box.h} rx={Math.min(64, island.box.h / 2)} />
            <rect className="island-land" x={island.box.x} y={island.box.y} width={island.box.w} height={island.box.h} rx={Math.min(64, island.box.h / 2)} />
            <text className="island-name" x={island.box.x + 40} y={island.box.y + 56} style={{ fontSize: Math.max(22, px(15)) }}>
              {island.name}
            </text>
            {island.regions.map((placed) => (
              <rect key={placed.region.id} className="region-land" x={placed.box.x} y={placed.box.y} width={placed.box.w} height={placed.box.h} rx={Math.min(36, placed.box.h / 2)} />
            ))}
          </g>
        ))}

        <g className="map-layer" data-layer="ideas" aria-hidden={level !== "ideas" || undefined}>
          {world.islands.flatMap((island) =>
            island.regions.map((placed) => (
              <text key={placed.region.id} className="region-name" x={placed.box.x + 26} y={placed.box.y + 32} style={{ fontSize: Math.max(13, px(11)) }}>
                {placed.region.name.toUpperCase()}
              </text>
            )),
          )}
          {shown.map((link) => (
            <path key={`${link.from.unit.id}-${link.to.unit.id}`} className="map-link" data-across={link.across || undefined} data-lit={lit?.has(link.to.unit.id) || undefined} d={curve(link)} />
          ))}
          {world.islands.flatMap((island) =>
            island.regions.flatMap((placed) =>
              placed.units.map((unit) => <Dot key={unit.unit.id} placed={unit} state={stateOf(unit.unit.id, knowledge, lit, before)} focus={unit.unit.id === focus} picked={unit.unit.id === picked} />),
            ),
          )}
        </g>

        <g className="map-layer" data-layer="regions" aria-hidden={level !== "regions" || undefined}>
          {world.regionRoads.filter((road) => storyRegions.has(road.from.region.id) && storyRegions.has(road.to.region.id)).map((road) => (
            <line key={`${road.from.region.id}-${road.to.region.id}`} className="map-road" {...ends(road.from.box, road.to.box)} strokeWidth={px(Math.min(12, 3 + road.links * 1.5))} />
          ))}
          {world.islands.flatMap((island) => island.regions.map((placed) => <Place key={placed.region.id} box={placed.box} name={placed.region.name} detail={`${known(placed.units)} of ${count(placed.units.length, "idea")} known`} px={px} />))}
        </g>

        <g className="map-layer" data-layer="islands" aria-hidden={level !== "islands" || undefined}>
          {world.islandRoads.map((road) => (
            <line key={`${road.from.name}-${road.to.name}`} className="map-road" {...ends(road.from.box, road.to.box)} strokeWidth={px(Math.min(14, 4 + road.links))} />
          ))}
          {world.islands.map((island) => {
            const units = island.regions.flatMap((placed) => placed.units);
            return <Place key={island.name} box={island.box} name={island.name} detail={`${count(island.regions.length, "region")}, ${known(units)} of ${count(units.length, "idea")} known`} px={px} big />;
          })}
        </g>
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

/** A region or an island seen from further out: one place, its name in the middle and how much of it is known. */
function Place({ box, name, detail, px, big }: { box: Box; name: string; detail: string; px: (pixels: number) => number; big?: boolean }) {
  const size = px(big ? 22 : 12);
  const small = px(big ? 15 : 11);
  // About as many characters per line as the land is wide; a name never spills past its land.
  const lines = wrap(big ? name : name.toUpperCase(), Math.max(6, Math.floor(box.w / (size * 0.72))), 4);
  const gap = size * 1.2;
  const height = lines.length * gap + small * 1.6;
  // The count shows only when there is room for it under the name.
  const withDetail = height <= box.h * 0.9;
  const top = box.y + box.h / 2 - ((withDetail ? height : lines.length * gap) / 2) + size * 0.85;
  return (
    <g className="map-place" data-big={big || undefined}>
      <text className="map-place-name" style={{ fontSize: size }}>
        {lines.map((line, index) => (
          <tspan key={index} x={box.x + box.w / 2} y={top + index * gap}>
            {line}
          </tspan>
        ))}
      </text>
      {withDetail && (
        <text className="map-place-detail" x={box.x + box.w / 2} y={top + (lines.length - 1) * gap + small * 1.6} style={{ fontSize: small }}>
          {detail}
        </text>
      )}
    </g>
  );
}

const count = (n: number, word: string) => `${n} ${word}${n === 1 ? "" : "s"}`;

/** A straight road between the edges of two boxes, along the line between their centres. */
function ends(a: Box, b: Box): { x1: number; y1: number; x2: number; y2: number } {
  const from = { x: a.x + a.w / 2, y: a.y + a.h / 2 };
  const to = { x: b.x + b.w / 2, y: b.y + b.h / 2 };
  const edge = (box: Box, centre: { x: number; y: number }, dx: number, dy: number) => {
    // How far along (dx, dy) the centre reaches the box's edge.
    const t = Math.min(dx === 0 ? Infinity : box.w / 2 / Math.abs(dx), dy === 0 ? Infinity : box.h / 2 / Math.abs(dy));
    return { x: centre.x + dx * t, y: centre.y + dy * t };
  };
  const start = edge(a, from, to.x - from.x, to.y - from.y);
  const end = edge(b, to, from.x - to.x, from.y - to.y);
  return { x1: start.x, y1: start.y, x2: end.x, y2: end.y };
}

function Dot({ placed, state, focus, picked }: { placed: PlacedUnit; state: DotState; focus: boolean; picked: boolean }) {
  const lines = wrap(placed.unit.title, 20, 2);
  return (
    <g className="map-dot" data-unit={placed.unit.id} data-state={state} data-focus={focus || undefined} data-picked={picked || undefined} transform={`translate(${placed.x} ${placed.y})`}>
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

/** The drawing area inside the map's padding, followed as it resizes. */
function useDrawingSize(svg: React.RefObject<SVGSVGElement | null>): Size | undefined {
  const [size, setSize] = useState<Size>();
  // Measured before the first paint, so the first frame is already readable.
  useLayoutEffect(() => {
    const element = svg.current;
    if (!element) return;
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
  }, [svg]);
  return size;
}

interface Look {
  readonly view: Box;
  readonly size: Size;
  readonly world: Box;
  readonly setView: (view: Box) => void;
  /** A tap that did not drag: on an idea, or on open map (undefined). */
  readonly pick: (id: UnitId | undefined) => void;
}

/** How far a pointer may move and still count as a tap, in CSS pixels. */
const tapSlop = 5;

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
    let dragFrom: { x: number; y: number; view: Box; id: number; unit: string | undefined; moved: boolean } | undefined;
    const down = (event: globalThis.PointerEvent) => {
      const now = latest.current;
      if (!now || event.button !== 0) return;
      // Read before capture, which sends every later event to the map itself.
      const unit = (event.target as Element | null)?.closest?.("[data-unit]")?.getAttribute("data-unit") ?? undefined;
      dragFrom = { x: event.clientX, y: event.clientY, view: now.view, id: event.pointerId, unit, moved: false };
      element.setPointerCapture(event.pointerId);
      element.dataset.dragging = "";
    };
    const move = (event: globalThis.PointerEvent) => {
      const now = latest.current;
      if (!now || !dragFrom || event.pointerId !== dragFrom.id) return;
      if (!dragFrom.moved && Math.hypot(event.clientX - dragFrom.x, event.clientY - dragFrom.y) < tapSlop) return;
      dragFrom.moved = true;
      const scale = scaleOf(dragFrom.view, now.size);
      now.setView(panBy(dragFrom.view, (dragFrom.x - event.clientX) / scale, (dragFrom.y - event.clientY) / scale, now.size, now.world));
    };
    const up = (event: globalThis.PointerEvent) => {
      if (dragFrom?.id !== event.pointerId) return;
      if (!dragFrom.moved && event.type === "pointerup") latest.current?.pick(dragFrom.unit === undefined ? undefined : unitId(dragFrom.unit));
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
