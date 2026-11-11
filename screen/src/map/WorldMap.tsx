import { useEffect, useRef, useState } from "react";
import type { Library, UnitId } from "@flawlezz/protocol";
import type { Box, Link, PlacedUnit, World } from "./world.ts";
import "./map.css";

interface WorldMapProps {
  readonly world: World;
  readonly knowledge: Library["knowledge"];
  /** Where the camera looks; it glides there over `glide` milliseconds. */
  readonly camera: Box;
  readonly glide?: number;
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
export function WorldMap({ world, knowledge, camera, glide = 0, focus, lit, before, label }: WorldMapProps) {
  const view = useCamera(camera, glide);
  return (
    <svg className="world-map" viewBox={`${view.x} ${view.y} ${view.w} ${view.h}`} preserveAspectRatio="xMidYMid meet" role="img" aria-label={label}>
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

/** The view, gliding to `target` with an ease in and out; instant under reduced motion. */
function useCamera(target: Box, glide: number): Box {
  const [view, setView] = useState(target);
  const current = useRef(target);
  const key = `${target.x} ${target.y} ${target.w} ${target.h}`;
  useEffect(() => {
    const from = current.current;
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    if (glide <= 0 || reduced) {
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

const mix = (a: number, b: number, t: number) => a + (b - a) * t;
