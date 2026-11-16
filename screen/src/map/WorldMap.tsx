import { useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { unitId, type Library, type UnitId } from "@flawlezz/protocol";
import { viewOf, type Box, type IslandPlace, type MapModel, type RegionPlace } from "./world.ts";
import { frame, levelAt, panBy, readableScale, scaleOf, zoomAt, type Size } from "./frame.ts";
import "./map.css";

interface WorldMapProps {
  readonly model: MapModel;
  readonly knowledge: Library["knowledge"];
  /** What the camera looks at: these ideas with some room around them, or all of the map. It glides there over `glide` milliseconds. */
  readonly look: readonly UnitId[] | "all";
  /** How wide a look at ideas is at least, in map units, so one idea is not a close-up. */
  readonly minimum?: number;
  readonly glide?: number;
  /**
   * A map to look around in: it never frames the camera smaller than its names read, showing
   * a readable part centred on `around` instead, and the learner drags, scrolls, pinches, or
   * uses the arrow and plus and minus keys to move and zoom, and taps an idea to see what it
   * builds on.
   */
  readonly explore?: boolean;
  /** What stays in view when the look cannot show all of itself readably; the look by default. */
  readonly around?: readonly UnitId[];
  /** Today's idea: ringed, and its region outlined as where the learner is. */
  readonly focus?: UnitId;
  /** Ideas that just became the learner's: they light up, with a pop. */
  readonly lit?: ReadonlySet<UnitId>;
  /** Ideas drawn as not known yet, whatever the knowledge says, until they light up. */
  readonly before?: ReadonlySet<UnitId>;
  /** The ideas this moment is about: the arcs between them stand out. */
  readonly story?: ReadonlySet<UnitId>;
  readonly label: string;
}

/** Height of one idea's row in a region's list, in map units; arcs are drawn on it. */
const row = 32;

/**
 * The learner's world: islands of whole domains, each with a card per region listing its
 * ideas foundations first, with arcs on the left for what builds on what. The browser lays
 * the cards out, so names are real text: full, left aligned, never cut. The camera zooms the
 * whole of it, and further out each card shows only its name and a row of its dots, and from
 * afar each island only its name, so a big map stays calm. Meaning never lives only in
 * colour: every dot has its state in its accessible name.
 */
export function WorldMap({ model, knowledge, look, minimum, glide = 0, explore, around, focus, lit, before, story, label }: WorldMapProps) {
  const element = useRef<HTMLDivElement>(null);
  const root = useRef<HTMLDivElement>(null);
  const size = useDrawingSize(element);
  const placed = usePlaced(root, model);

  const lookKey = look === "all" ? "all" : look.join(" ");
  const camera = placed ? (look === "all" ? placed.bounds : viewOf(placed.at, placed.bounds, look, minimum)) : undefined;
  const aroundBox = placed && around ? viewOf(placed.at, placed.bounds, around, minimum) : undefined;
  const target = camera && (explore && size ? frame(camera, size, placed!.bounds, aroundBox) : camera);
  const glided = useCamera(target, glide, `${lookKey} ${placed ? "placed" : ""}`);
  // Where the learner moved to; a new look takes the view back.
  const [own, setOwn] = useState<Box>();
  useEffect(() => setOwn(undefined), [lookKey]);
  const view = own ?? glided;
  const [picked, setPicked] = useState<UnitId>();
  useLook(element, explore && size && view && placed ? { view, size, world: placed.bounds, setView: setOwn, pick: (id) => setPicked((old) => (id === old ? undefined : id)) } : undefined);
  const zoom = (factor: number) => size && view && placed && setOwn(zoomAt(view, factor, { x: view.x + view.w / 2, y: view.y + view.h / 2 }, size, placed.bounds));

  // The view fills the drawing area the way an SVG viewBox meets it: all of it shows, centred.
  const scale = size && view ? Math.min(size.w / view.w, size.h / view.h) : readableScale;
  const shift = size && view ? { x: size.left + (size.w - view.w * scale) / 2 - view.x * scale, y: size.top + (size.h - view.h * scale) / 2 - view.y * scale } : { x: 0, y: 0 };
  const level = levelAt(size && view ? scaleOf(view, size) : readableScale);
  const stateFor = (id: UnitId) => stateOf(id, knowledge, lit, before);

  return (
    <>
      <div
        ref={element}
        className="world-map"
        data-explore={explore || undefined}
        data-level={level}
        role="img"
        aria-label={explore ? `${label}. Drag, or use the arrow keys, to look around; plus and minus zoom. Tap an idea to see what it builds on.` : label}
        tabIndex={explore ? 0 : undefined}
      >
        <div
          ref={root}
          className="map-world"
          aria-hidden
          style={{ transform: `translate(${shift.x}px, ${shift.y}px) scale(${scale})`, visibility: view ? undefined : "hidden", "--inverse": 1 / scale } as React.CSSProperties}
        >
          {model.islands.map((island) => (
            <Island key={island.name} island={island} stateFor={stateFor} focus={focus} story={story} picked={picked} />
          ))}
        </div>
      </div>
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
const isKnown = (state: DotState) => state === "knows" || state === "lit";

interface Marks {
  readonly stateFor: (id: UnitId) => DotState;
  readonly focus?: UnitId;
  readonly story?: ReadonlySet<UnitId>;
  readonly picked?: UnitId;
}

/** One island: its name, its region cards, and from afar its name and how much of it is known. */
function Island({ island, ...marks }: { island: IslandPlace } & Marks) {
  const ideas = island.regions.flatMap((region) => region.ideas);
  const known = ideas.filter((unit) => isKnown(marks.stateFor(unit.id))).length;
  return (
    <section className="map-island" data-main={island.main || undefined}>
      <h3 className="map-island-name">{island.name}</h3>
      <div className="map-regions">
        {island.regions.map((region) => (
          <RegionCard key={region.region.id} place={region} {...marks} />
        ))}
      </div>
      <div className="map-far map-island-far">
        <span className="map-far-name">{island.name}</span>
        <Progress known={known} total={ideas.length} />
      </div>
    </section>
  );
}

function Progress({ known, total }: { known: number; total: number }) {
  return (
    <span className="map-progress" title={`${known} of ${total} known`}>
      <i style={{ width: `${total === 0 ? 0 : (known / total) * 100}%` }} />
    </span>
  );
}

/** How far an arc bows out to the left: further for ideas further apart, so arcs nest instead of overlapping. */
const bow = (rows: number) => Math.min(96, 6 + rows * 12);

/** A region's card: its name, how much of it is known, and its ideas as a list with arcs; from further out, its name and a row of dots. */
function RegionCard({ place, stateFor, focus, story, picked }: { place: RegionPlace } & Marks) {
  const states = place.ideas.map((unit) => stateFor(unit.id));
  const known = states.filter(isKnown).length;
  const gutter = Math.max(0, ...place.arcs.map((arc) => bow(arc.to - arc.from) - 3));
  const here = place.ideas.some((unit) => unit.id === focus);
  const isLit = ({ from, to }: { from: number; to: number }) => {
    const [a, b] = [place.ideas[from]!.id, place.ideas[to]!.id];
    return (story?.has(a) && story.has(b)) || a === picked || b === picked;
  };
  return (
    <article className="map-region" data-here={here || undefined} style={{ "--gutter": `${gutter}px` } as React.CSSProperties}>
      <header className="map-region-head">
        <h4>{place.region.name}</h4>
        <Progress known={known} total={place.ideas.length} />
      </header>
      <div className="map-ideas">
        <svg className="map-arcs" width={gutter + 8} height={place.ideas.length * row} aria-hidden>
          {[...place.arcs].sort((a, b) => Number(isLit(a)) - Number(isLit(b))).map((arc) => {
            const top = arc.from * row + row / 2;
            const bottom = arc.to * row + row / 2;
            // From the middle of one dot to the middle of the other; the dots cover the ends.
            const x = gutter + 7;
            return <path key={`${arc.from}-${arc.to}`} className="map-arc" data-lit={isLit(arc) || undefined} d={`M ${x} ${top} A ${bow(arc.to - arc.from)} ${(bottom - top) / 2} 0 0 0 ${x} ${bottom}`} />;
          })}
        </svg>
        <ol>
          {place.ideas.map((unit, index) => {
            const state = states[index]!;
            const outside = unit.id === picked ? place.outside.get(unit.id) : undefined;
            return (
              <li key={unit.id} className="map-idea" data-unit={unit.id} data-state={state} data-focus={unit.id === focus || undefined} data-picked={unit.id === picked || undefined} title={`${unit.title}: ${stateWords[state]}`}>
                <span className="map-dot" />
                <span className="map-idea-name">{unit.title}</span>
                {outside && (
                  <span className="map-idea-outside">
                    Also builds on {outside.map((need, i) => `${i > 0 ? (i === outside.length - 1 ? " and " : ", ") : ""}${need.unit.title} (${need.region.name})`).join("")}
                  </span>
                )}
              </li>
            );
          })}
        </ol>
      </div>
      <div className="map-far">
        <span className="map-far-name">{place.region.name}</span>
        <span className="map-strip">
          {states.map((state, index) => (
            <i key={index} data-state={state} data-focus={place.ideas[index]!.id === focus || undefined} />
          ))}
        </span>
      </div>
    </article>
  );
}

interface Placed {
  /** The whole map, in map units. */
  readonly bounds: Box;
  /** Each idea's row, its dot and full name, in map units. */
  readonly at: ReadonlyMap<UnitId, Box>;
}

/**
 * Where the browser put the map and each idea, in map units (unzoomed CSS pixels), measured
 * before paint and again whenever the map's size changes, such as when a font loads.
 */
function usePlaced(root: React.RefObject<HTMLDivElement | null>, model: MapModel): Placed | undefined {
  const [placed, setPlaced] = useState<Placed>();
  useLayoutEffect(() => {
    const element = root.current;
    if (!element) return;
    const measure = () => {
      const origin = element.getBoundingClientRect();
      // The map is drawn zoomed; its own width undoes the zoom.
      const scale = origin.width / element.offsetWidth || 1;
      const at = new Map<UnitId, Box>();
      for (const idea of element.querySelectorAll<HTMLElement>(".map-idea[data-unit]")) {
        const rect = idea.getBoundingClientRect();
        const id = idea.dataset.unit!;
        at.set(unitId(id), { x: (rect.left - origin.left) / scale, y: (rect.top - origin.top) / scale, w: rect.width / scale, h: rect.height / scale });
      }
      setPlaced({ bounds: { x: 0, y: 0, w: element.offsetWidth, h: element.offsetHeight }, at });
    };
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    return () => observer.disconnect();
  }, [root, model]);
  return placed;
}

/**
 * The view, gliding to `target` with an ease in and out when the camera (`cameraKey`) moves;
 * instant under reduced motion, and when only the drawing area changed size.
 */
function useCamera(target: Box | undefined, glide: number, cameraKey: string): Box | undefined {
  const [view, setView] = useState(target);
  const current = useRef(target);
  const lastCamera = useRef(cameraKey);
  const key = target ? `${target.x} ${target.y} ${target.w} ${target.h}` : "";
  // Before paint, so the map never shows a frame at the old view after it was placed.
  useLayoutEffect(() => {
    if (!target) return;
    const from = current.current;
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    const moved = lastCamera.current !== cameraKey;
    lastCamera.current = cameraKey;
    if (!from || glide <= 0 || reduced || !moved) {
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

/** The drawing area inside the map's padding, and where it starts, followed as it resizes. */
function useDrawingSize(container: React.RefObject<HTMLDivElement | null>): (Size & { readonly left: number; readonly top: number }) | undefined {
  const [size, setSize] = useState<Size & { left: number; top: number }>();
  // Measured before the first paint, so the first frame is already readable.
  useLayoutEffect(() => {
    const element = container.current;
    if (!element) return;
    const read = () => {
      const style = getComputedStyle(element);
      const left = parseFloat(style.paddingLeft);
      const top = parseFloat(style.paddingTop);
      const w = element.clientWidth - left - parseFloat(style.paddingRight);
      const h = element.clientHeight - top - parseFloat(style.paddingBottom);
      if (w > 0 && h > 0) setSize((old) => (old?.w === w && old.h === h && old.left === left && old.top === top ? old : { w, h, left, top }));
    };
    read();
    const observer = new ResizeObserver(read);
    observer.observe(element);
    return () => observer.disconnect();
  }, [container]);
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
function useLook(container: React.RefObject<HTMLDivElement | null>, look: Look | undefined) {
  const latest = useRef(look);
  latest.current = look;
  const on = look !== undefined;
  useEffect(() => {
    const element = container.current;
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
  }, [container, on]);
}

const mix = (a: number, b: number, t: number) => a + (b - a) * t;
