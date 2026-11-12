import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { clamp, panBy, startCamera, toPage, unit, zoomAround, type Camera, type View } from "./ink-camera.ts";
import { bounds, compact, erase, eraserReach, lassoed, moved, paintOrder, pageWidth, penSize, pieces, ruleGap, scribbledOut, speedPressure, straightened, strokePath, type Box, type Pen, type Stroke } from "./ink.ts";

export type InkTool = "pen" | "marker" | "eraser" | "lasso";

interface InkCanvasProps {
  readonly strokes: readonly Stroke[];
  /** Strokes drawn, erased or moved; called once the pointer lifts. */
  readonly onChange: (strokes: readonly Stroke[]) => void;
  readonly tool: InkTool;
  /** The pen's colour; the marker has its own. */
  readonly color: "ink" | "accent";
  readonly readOnly: boolean;
  /** False when the page is full: the eraser and the lasso still work, the pens do not. */
  readonly canAdd: boolean;
  readonly label: string;
  /** A two finger tap. */
  readonly onUndo: () => void;
  /** A three finger tap. */
  readonly onRedo: () => void;
}

/** Room left below the lowest ink, in page units, so there is always space to keep writing. */
const roomBelow = 320;
/** How long the pen rests at the end of a line before it snaps straight, in milliseconds. */
const holdTime = 450;
/** How long crossed out or erased ink takes to fade, in milliseconds. */
const fadeTime = 220;
/** How long the eraser's trail lingers, in milliseconds. */
const trailTime = 160;
/** After a pen lifts, fingers are ignored this long: the palm usually lands or lifts just then. */
const palmTime = 400;

type Action =
  | { kind: "draw"; id: number; pen: Pen; points: number[]; ahead: number[]; at: number; straight: boolean; anchor: [number, number] }
  | { kind: "erase"; id: number; left: readonly Stroke[]; trail: { x: number; y: number; at: number }[] }
  | { kind: "lasso"; id: number; loop: number[] }
  | { kind: "move"; id: number; from: [number, number]; by: [number, number] };

interface Fingers {
  readonly at: Map<number, { x: number; y: number }>;
  started: number;
  most: number;
  travel: number;
  /** Whether these fingers pan and zoom; a single finger that has never seen a pen draws instead. */
  gesture: boolean;
}

interface Colors {
  ink: string;
  accent: string;
  marker: string;
  rule: string;
  soft: string;
  /** How strong the marker is: lighter on dark paper, where light ink lies on it. */
  marking: number;
}

const paths = new WeakMap<Stroke, Path2D>();
function pathOf(stroke: Stroke): Path2D {
  let path = paths.get(stroke);
  if (!path) paths.set(stroke, (path = new Path2D(strokePath(stroke.points, stroke.pen))));
  return path;
}

const quiet = () => typeof matchMedia !== "undefined" && matchMedia("(prefers-reduced-motion: reduce)").matches;

/**
 * A page to write on with a Pencil, a finger or a mouse, made to feel like paper: scribble over
 * ink to cross it out, rest the pen at the end of a line to make it straight, lasso ink to move
 * it, pinch to zoom. The page is `pageWidth` units wide at any size, so writing keeps its place on
 * a phone and on the Mac, and it grows downward as the writing does.
 *
 * Once a Pencil has touched it, fingers pan and zoom and never draw, so a resting palm leaves no
 * marks; before that a single finger draws, and two fingers pan and zoom. A two finger tap undoes
 * and a three finger tap redoes, as in other note apps.
 */
export function InkCanvas({ strokes, onChange, tool, color, readOnly, canAdd, label, onUndo, onRedo }: InkCanvasProps) {
  const box = useRef<HTMLDivElement>(null);
  const base = useRef<HTMLCanvasElement>(null);
  const top = useRef<HTMLCanvasElement>(null);
  const [view, setView] = useState<View>({ width: 0, height: 0 });
  const [camera, setCamera] = useState<Camera>(startCamera);
  const [selection, setSelection] = useState<readonly number[]>([]);
  const [busy, setBusy] = useState(false);
  const [colorsVersion, setColorsVersion] = useState(0);
  const colors = useRef<Colors>({ ink: "#1f1d33", accent: "#5b5bf0", marker: "#ffc53d", rule: "#ece3d6", soft: "#6d6a85", marking: 0.45 });
  const action = useRef<Action | undefined>(undefined);
  const fingers = useRef<Fingers | undefined>(undefined);
  const hover = useRef<{ x: number; y: number } | undefined>(undefined);
  const fades = useRef<{ stroke: Stroke; at: number }[]>([]);
  const penSeen = useRef(false);
  const penLifted = useRef(0);
  const hold = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const frame = useRef(0);

  const lowest = strokes.reduce((low, stroke) => stroke.points.reduce((l, n, i) => (i % 3 === 1 ? Math.max(l, n) : l), low), 0);
  const pageHeight = Math.max(lowest + roomBelow, view.width > 0 ? (view.height * pageWidth) / view.width : 0);
  // The latest values, for pointer handlers and timers that outlive a render.
  const now = useRef({ strokes, camera, view, pageHeight, selection, tool, color, readOnly, canAdd, onChange, onUndo, onRedo });
  now.current = { strokes, camera, view, pageHeight, selection, tool, color, readOnly, canAdd, onChange, onUndo, onRedo };

  useLayoutEffect(() => {
    const element = box.current!;
    const observer = new ResizeObserver(() => setView({ width: element.clientWidth, height: element.clientHeight }));
    observer.observe(element);
    const readColors = () => {
      const style = getComputedStyle(element);
      const value = (name: string, fallback: string) => style.getPropertyValue(name).trim() || fallback;
      colors.current = { ink: style.color, accent: value("--primary", colors.current.accent), marker: value("--sun", colors.current.marker), rule: value("--line", colors.current.rule), soft: value("--soft", colors.current.soft), marking: scheme.matches ? 0.32 : 0.45 };
      setColorsVersion((v) => v + 1);
    };
    const scheme = matchMedia("(prefers-color-scheme: dark)");
    readColors();
    scheme.addEventListener("change", readColors);
    return () => {
      observer.disconnect();
      scheme.removeEventListener("change", readColors);
    };
  }, []);

  // The view can grow or the writing shrink: keep looking at the page.
  useEffect(() => setCamera((c) => clamp(c, view, pageHeight)), [view, pageHeight]);
  useEffect(() => setSelection([]), [tool, strokes.length]);
  useEffect(() => () => clearTimeout(hold.current), []);

  const fillFor = (pen: Pen) => (pen === "ink" ? colors.current.ink : pen === "accent" ? colors.current.accent : colors.current.marker);

  const prepare = (canvas: HTMLCanvasElement) => {
    const context = canvas.getContext("2d")!;
    const ratio = window.devicePixelRatio || 1;
    const { camera: c, view: v } = now.current;
    const u = unit(c, v) * ratio;
    context.setTransform(1, 0, 0, 1, 0, 0);
    context.clearRect(0, 0, canvas.width, canvas.height);
    context.setTransform(u, 0, 0, u, -c.x * u, -c.y * u);
    return { context, u: u / ratio };
  };

  const paintStroke = (context: CanvasRenderingContext2D, stroke: Stroke, path = pathOf(stroke), fade = 1) => {
    const marker = stroke.pen === "marker";
    context.globalAlpha = (marker ? colors.current.marking : 1) * fade;
    context.fillStyle = fillFor(stroke.pen);
    context.fill(path);
    context.globalAlpha = 1;
  };

  /** The page: rules, then the ink, with a lassoed selection where it is being dragged to. */
  const drawBase = () => {
    const canvas = base.current;
    const { view: v, camera: c, strokes: all, selection: chosen, pageHeight: height } = now.current;
    if (!canvas || v.width === 0) return;
    const { context, u } = prepare(canvas);
    const visibleTop = c.y;
    const visibleBottom = c.y + v.height / u;
    context.fillStyle = colors.current.rule;
    for (let y = Math.ceil(visibleTop / ruleGap) * ruleGap || ruleGap; y < visibleBottom; y += ruleGap) context.fillRect(0, y, pageWidth, 1 / u);
    const shift = action.current?.kind === "move" ? action.current.by : undefined;
    const picked = new Set(chosen);
    for (const stroke of paintOrder(all)) {
      const index = all.indexOf(stroke);
      if (shift && picked.has(index)) {
        context.save();
        context.translate(shift[0], shift[1]);
        paintStroke(context, stroke);
        context.restore();
      } else paintStroke(context, stroke);
    }
    // Where the view is on a page taller than it.
    const seen = v.height / u;
    if (height > seen + 1) {
      const ratio = window.devicePixelRatio || 1;
      context.setTransform(ratio, 0, 0, ratio, 0, 0);
      const length = Math.max(24, (v.height * seen) / height);
      const at = ((v.height - length) * c.y) / (height - seen);
      context.globalAlpha = 0.35;
      context.fillStyle = colors.current.soft;
      context.beginPath();
      context.roundRect(v.width - 6, at + 2, 3, length - 4, 2);
      context.fill();
      context.globalAlpha = 1;
    }
  };

  /** What moves: the stroke being drawn, the lasso, the eraser's trail, fading ink, the hover dot. */
  const drawTop = () => {
    const canvas = top.current;
    if (!canvas || now.current.view.width === 0) return;
    const { context, u } = prepare(canvas);
    const time = performance.now();
    fades.current = fades.current.filter((f) => time - f.at < fadeTime);
    for (const fade of fades.current) paintStroke(context, fade.stroke, pathOf(fade.stroke), 1 - (time - fade.at) / fadeTime);
    const live = action.current;
    if (live?.kind === "draw" && live.points.length > 0) {
      paintStroke(context, { pen: live.pen, points: live.points }, new Path2D(strokePath([...live.points, ...live.ahead], live.pen, false)));
    } else if (live?.kind === "lasso" && live.loop.length > 2) {
      context.beginPath();
      context.moveTo(live.loop[0]!, live.loop[1]!);
      for (let i = 2; i + 1 < live.loop.length; i += 2) context.lineTo(live.loop[i]!, live.loop[i + 1]!);
      context.closePath();
      context.fillStyle = colors.current.accent;
      context.globalAlpha = 0.06;
      context.fill();
      context.globalAlpha = 1;
      context.setLineDash([6 / u, 5 / u]);
      context.lineWidth = 1.5 / u;
      context.strokeStyle = colors.current.accent;
      context.stroke();
      context.setLineDash([]);
    } else if (live?.kind === "erase") {
      live.trail = live.trail.filter((p) => time - p.at < trailTime);
      if (live.trail.length > 1) {
        context.lineCap = "round";
        context.lineJoin = "round";
        context.strokeStyle = colors.current.soft;
        for (let i = 1; i < live.trail.length; i++) {
          const p = live.trail[i]!;
          const q = live.trail[i - 1]!;
          context.globalAlpha = 0.3 * (1 - (time - p.at) / trailTime);
          context.lineWidth = 2 * eraserReach * (1 - (time - p.at) / trailTime);
          context.beginPath();
          context.moveTo(q.x, q.y);
          context.lineTo(p.x, p.y);
          context.stroke();
        }
        context.globalAlpha = 1;
      }
    }
    const chosenBox = selectionBox();
    if (chosenBox) {
      context.setLineDash([6 / u, 5 / u]);
      context.lineWidth = 1.5 / u;
      context.strokeStyle = colors.current.accent;
      context.beginPath();
      context.roundRect(chosenBox.x, chosenBox.y, chosenBox.width, chosenBox.height, 8 / u);
      context.stroke();
      context.setLineDash([]);
    }
    const dot = hover.current;
    if (dot && !live && !now.current.readOnly) {
      const { tool: t, color: c } = now.current;
      context.beginPath();
      if (t === "eraser") {
        context.arc(dot.x, dot.y, eraserReach, 0, Math.PI * 2);
        context.lineWidth = 1 / u;
        context.strokeStyle = colors.current.soft;
        context.stroke();
      } else if (t === "pen" || t === "marker") {
        const pen: Pen = t === "marker" ? "marker" : c;
        context.arc(dot.x, dot.y, Math.max(penSize(pen) / 2, 2 / u), 0, Math.PI * 2);
        context.globalAlpha = pen === "marker" ? colors.current.marking : 0.55;
        context.fillStyle = fillFor(pen);
        context.fill();
        context.globalAlpha = 1;
      }
    }
    const trailing = live?.kind === "erase" && live.trail.length > 0;
    if (fades.current.length > 0 || trailing) frame.current = requestAnimationFrame(drawTop);
  };

  const redraw = () => {
    cancelAnimationFrame(frame.current);
    frame.current = requestAnimationFrame(() => {
      drawBase();
      drawTop();
    });
  };
  const redrawTop = () => {
    cancelAnimationFrame(frame.current);
    frame.current = requestAnimationFrame(drawTop);
  };

  useEffect(redraw, [strokes, camera, view, selection, colorsVersion, readOnly]);

  /** The box around the lassoed strokes, where they are being dragged to. */
  const selectionBox = (): Box | undefined => {
    const { selection: chosen, strokes: all } = now.current;
    if (chosen.length === 0) return undefined;
    const b = bounds(chosen.map((i) => all[i]!).filter(Boolean), 10);
    if (!b) return undefined;
    const shift = action.current?.kind === "move" ? action.current.by : [0, 0];
    return { ...b, x: b.x + shift[0]!, y: b.y + shift[1]! };
  };

  const pageAt = (event: { clientX: number; clientY: number }) => {
    const rect = box.current!.getBoundingClientRect();
    return toPage(now.current.camera, now.current.view, event.clientX - rect.left, event.clientY - rect.top);
  };
  const screenAt = (event: { clientX: number; clientY: number }) => {
    const rect = box.current!.getBoundingClientRect();
    return { x: event.clientX - rect.left, y: event.clientY - rect.top };
  };

  const moveCamera = (next: (c: Camera) => Camera) =>
    setCamera((c) => {
      const moved = clamp(next(c), now.current.view, now.current.pageHeight);
      now.current.camera = moved;
      return moved;
    });

  const fadeOut = (gone: readonly Stroke[]) => {
    if (quiet()) return;
    const at = performance.now();
    fades.current.push(...gone.map((stroke) => ({ stroke, at })));
  };

  const armHold = () => {
    clearTimeout(hold.current);
    hold.current = setTimeout(() => {
      const live = action.current;
      if (live?.kind !== "draw" || live.straight) return;
      const [x, y] = live.anchor;
      const line = straightened(live.points, x, y);
      if (!line) return;
      live.points = line;
      live.ahead = [];
      live.straight = true;
      redrawTop();
    }, holdTime);
  };

  const begin = (event: React.PointerEvent) => {
    const { tool: t, color: c, readOnly: frozen, selection: chosen } = now.current;
    const [x, y] = pageAt(event);
    const id = event.pointerId;
    const chosenBox = selectionBox();
    if (chosenBox && x >= chosenBox.x && x <= chosenBox.x + chosenBox.width && y >= chosenBox.y && y <= chosenBox.y + chosenBox.height) {
      action.current = { kind: "move", id, from: [x, y], by: [0, 0] };
      setBusy(true);
      return;
    }
    if (chosen.length > 0) setSelection([]);
    if (frozen) return;
    if (t === "eraser") {
      const left = erase(now.current.strokes, x, y);
      fadeOut(now.current.strokes.filter((s) => !left.includes(s)));
      action.current = { kind: "erase", id, left, trail: [{ x, y, at: performance.now() }] };
      drawBase();
    } else if (t === "lasso") {
      action.current = { kind: "lasso", id, loop: [x, y] };
    } else if (!now.current.canAdd) {
      return;
    } else {
      const pen: Pen = t === "marker" ? "marker" : c;
      action.current = { kind: "draw", id, pen, points: [x, y, event.pointerType === "pen" ? event.pressure || 0.5 : 0.55], ahead: [], at: event.timeStamp, straight: false, anchor: [x, y] };
      armHold();
    }
    setBusy(true);
    redrawTop();
  };

  const follow = (event: React.PointerEvent) => {
    const live = action.current;
    if (!live || live.id !== event.pointerId) return;
    const native = event.nativeEvent;
    const coalesced = native.getCoalescedEvents?.() ?? [];
    // Some browsers give coalesced events a wrong pointer id; their positions are still right.
    const events = coalesced.length > 0 ? coalesced : [native];
    if (live.kind === "draw") {
      for (const each of events) {
        const [x, y] = pageAt(each);
        if (live.straight) {
          live.points = straightened(live.points, x, y, false)!;
        } else {
          const [px, py] = [live.points.at(-3)!, live.points.at(-2)!];
          const step = Math.hypot(x - px, y - py);
          if (step < 0.5) continue;
          const pressure = event.pointerType === "pen" ? each.pressure || 0.5 : live.points.at(-1)! * 0.6 + speedPressure(step / Math.max(1, each.timeStamp - live.at)) * 0.4;
          live.points.push(x, y, pressure);
          live.at = each.timeStamp;
        }
        // Resting counts from the last real move, so a shaky hand still snaps.
        if (Math.hypot(x - live.anchor[0], y - live.anchor[1]) * unit(now.current.camera, now.current.view) > 4) {
          live.anchor = [x, y];
          if (!live.straight) armHold();
        }
      }
      live.ahead = live.straight ? [] : (native.getPredictedEvents?.() ?? []).flatMap((p) => [...pageAt(p), live.points.at(-1)!]);
    } else if (live.kind === "erase") {
      for (const each of events) {
        const [x, y] = pageAt(each);
        const left = erase(live.left, x, y);
        if (left.length !== live.left.length) {
          fadeOut(live.left.filter((s) => !left.includes(s)));
          live.left = left;
          drawBase();
        }
        live.trail.push({ x, y, at: performance.now() });
      }
    } else if (live.kind === "lasso") {
      for (const each of events) live.loop.push(...pageAt(each));
    } else {
      const [x, y] = pageAt(native);
      live.by = [x - live.from[0], y - live.from[1]];
      drawBase();
    }
    redrawTop();
  };

  const finish = (event: React.PointerEvent, cancelled = false) => {
    const live = action.current;
    if (!live || live.id !== event.pointerId) return;
    action.current = undefined;
    clearTimeout(hold.current);
    setBusy(false);
    if (event.pointerType === "pen") penLifted.current = performance.now();
    const { strokes: all, onChange: change, selection: chosen } = now.current;
    if (cancelled) {
      redraw();
      return;
    }
    if (live.kind === "draw") {
      const stroke: Stroke = { pen: live.pen, points: compact(live.points) };
      const crossed = live.pen !== "marker" && !live.straight ? scribbledOut(all, stroke.points) : undefined;
      if (crossed) {
        fadeOut([...crossed, stroke]);
        change(all.filter((s) => !crossed.includes(s)));
      } else change([...all, ...pieces(stroke)]);
    } else if (live.kind === "erase") {
      if (live.left.length !== all.length) change(live.left);
    } else if (live.kind === "lasso") {
      setSelection(lassoed(all, live.loop));
    } else if (live.by[0] !== 0 || live.by[1] !== 0) {
      const picked = new Set(chosen);
      change(all.map((s, i) => (picked.has(i) ? moved(s, live.by[0], live.by[1]) : s)));
    }
    redraw();
  };

  /** Fingers pan and pinch; a quick tap with two fingers undoes, with three redoes. */
  const fingerDown = (event: React.PointerEvent) => {
    const at = screenAt(event);
    const live = action.current;
    let hand = fingers.current;
    if (!hand) hand = fingers.current = { at: new Map(), started: event.timeStamp, most: 0, travel: 0, gesture: false };
    const palm = penSeen.current && (live !== undefined || performance.now() - penLifted.current < palmTime);
    if (palm) {
      if (hand.at.size === 0) fingers.current = undefined;
      return;
    }
    hand.at.set(event.pointerId, at);
    hand.most = Math.max(hand.most, hand.at.size);
    if (hand.at.size >= 2 || penSeen.current || now.current.readOnly) {
      // A second finger right after the first means a gesture, not a stroke.
      if (live && live.kind !== "move" && !penSeen.current) {
        action.current = undefined;
        clearTimeout(hold.current);
        setBusy(false);
        redraw();
      }
      hand.gesture = true;
      return;
    }
    begin(event);
  };

  const fingerMove = (event: React.PointerEvent) => {
    const hand = fingers.current;
    const before = hand?.at.get(event.pointerId);
    if (!hand || !before) return;
    if (!hand.gesture) {
      follow(event);
      return;
    }
    const after = screenAt(event);
    const points = [...hand.at.values()];
    const middle = (list: { x: number; y: number }[]) => ({ x: list.reduce((s, p) => s + p.x, 0) / list.length, y: list.reduce((s, p) => s + p.y, 0) / list.length });
    const spread = (list: { x: number; y: number }[], m: { x: number; y: number }) => list.reduce((s, p) => s + Math.hypot(p.x - m.x, p.y - m.y), 0) / list.length;
    const oldMiddle = middle(points);
    const oldSpread = spread(points, oldMiddle);
    hand.at.set(event.pointerId, after);
    const next = [...hand.at.values()];
    const newMiddle = middle(next);
    const newSpread = spread(next, newMiddle);
    hand.travel += Math.hypot(after.x - before.x, after.y - before.y);
    moveCamera((c) => {
      const panned = panBy(c, now.current.view, newMiddle.x - oldMiddle.x, newMiddle.y - oldMiddle.y);
      return next.length >= 2 && oldSpread > 0 ? zoomAround(panned, now.current.view, c.zoom * (newSpread / oldSpread), newMiddle.x, newMiddle.y) : panned;
    });
  };

  const fingerUp = (event: React.PointerEvent, cancelled: boolean) => {
    const hand = fingers.current;
    if (!hand || !hand.at.has(event.pointerId)) return;
    hand.at.delete(event.pointerId);
    if (!hand.gesture) finish(event, cancelled);
    if (hand.at.size > 0) return;
    fingers.current = undefined;
    const tap = hand.gesture && !cancelled && event.timeStamp - hand.started < 300 && hand.travel < 12;
    if (tap && hand.most === 2) now.current.onUndo();
    else if (tap && hand.most === 3) now.current.onRedo();
  };

  const down = (event: React.PointerEvent<HTMLCanvasElement>) => {
    if (event.target !== top.current) return;
    if (event.pointerType === "touch") {
      fingerDown(event);
      return;
    }
    if (event.button !== 0 || action.current) return;
    if (event.pointerType === "pen") penSeen.current = true;
    try {
      // Keeps the stroke going when the pen slips past the edge; a pointer that already lifted cannot be captured.
      event.currentTarget.setPointerCapture(event.pointerId);
    } catch {
      // Drawing works without it.
    }
    event.preventDefault();
    hover.current = undefined;
    begin(event);
  };
  const move = (event: React.PointerEvent<HTMLCanvasElement>) => {
    if (event.pointerType === "touch") {
      fingerMove(event);
      return;
    }
    if (!action.current && event.buttons === 0) {
      const [x, y] = pageAt(event);
      hover.current = { x, y };
      redrawTop();
      return;
    }
    follow(event);
  };
  const end = (event: React.PointerEvent<HTMLCanvasElement>, cancelled: boolean) => {
    if (event.pointerType === "touch") fingerUp(event, cancelled);
    else finish(event, cancelled);
  };
  const up = (event: React.PointerEvent<HTMLCanvasElement>) => end(event, false);
  const cancel = (event: React.PointerEvent<HTMLCanvasElement>) => end(event, true);
  const leave = () => {
    if (!hover.current) return;
    hover.current = undefined;
    redrawTop();
  };

  // Scrolling and pinching with a trackpad or a mouse wheel; React cannot stop a page from scrolling with its own wheel handler.
  useEffect(() => {
    const element = box.current!;
    const wheel = (event: WheelEvent) => {
      event.preventDefault();
      const rect = element.getBoundingClientRect();
      if (event.ctrlKey) moveCamera((c) => zoomAround(c, now.current.view, c.zoom * Math.exp(-event.deltaY * 0.01), event.clientX - rect.left, event.clientY - rect.top));
      else moveCamera((c) => panBy(c, now.current.view, -event.deltaX, -event.deltaY));
    };
    // Safari reports a trackpad pinch as gesture events; a touch pinch arrives as pointers instead.
    let pinchFrom = 1;
    const gesture = (event: Event) => {
      event.preventDefault();
      if (fingers.current) return;
      const pinch = event as Event & { scale: number; clientX: number; clientY: number };
      const rect = element.getBoundingClientRect();
      if (event.type === "gesturestart") pinchFrom = now.current.camera.zoom;
      else moveCamera((c) => zoomAround(c, now.current.view, pinchFrom * pinch.scale, pinch.clientX - rect.left, pinch.clientY - rect.top));
    };
    element.addEventListener("wheel", wheel, { passive: false });
    for (const type of ["gesturestart", "gesturechange"]) element.addEventListener(type, gesture);
    return () => {
      element.removeEventListener("wheel", wheel);
      for (const type of ["gesturestart", "gesturechange"]) element.removeEventListener(type, gesture);
    };
    // moveCamera reads everything through refs.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const removeChosen = () => {
    const picked = new Set(selection);
    fadeOut(strokes.filter((_, i) => picked.has(i)));
    onChange(strokes.filter((_, i) => !picked.has(i)));
    redrawTop();
  };

  const keys = (event: React.KeyboardEvent) => {
    if (selection.length === 0) return;
    if (event.key === "Backspace" || event.key === "Delete") {
      event.preventDefault();
      removeChosen();
    } else if (event.key === "Escape") setSelection([]);
  };

  const ratio = typeof window === "undefined" ? 1 : window.devicePixelRatio || 1;
  const chosenBox = !busy ? selectionBox() : undefined;
  const u = unit(camera, view);
  return (
    <div ref={box} className="ink" data-tool={tool} data-read-only={readOnly || undefined} onKeyDown={keys}>
      {[base, top].map((ref, i) => (
        <canvas
          key={i}
          ref={ref}
          className={i === 0 ? "ink-page" : "ink-live"}
          {...(i === 1 ? { role: "img", "aria-label": label, tabIndex: selection.length > 0 ? 0 : -1 } : { "aria-hidden": true })}
          width={Math.round(view.width * ratio)}
          height={Math.round(view.height * ratio)}
          style={{ width: view.width, height: view.height }}
          {...(i === 1 ? { onPointerDown: down, onPointerMove: move, onPointerUp: up, onPointerCancel: cancel, onPointerLeave: leave } : {})}
        />
      ))}
      {camera.zoom > 1.05 && (
        <button type="button" className="ink-zoom" onClick={() => moveCamera((c) => ({ x: 0, y: c.y, zoom: 1 }))} title="Show the whole width">
          {Math.round(camera.zoom * 100)}%
        </button>
      )}
      {chosenBox && (
        <div className="ink-chosen" style={{ left: Math.min(view.width - 90, Math.max(4, (chosenBox.x - camera.x) * u)), top: Math.max(4, (chosenBox.y - camera.y) * u - 40) }}>
          <button type="button" className="pad-tool" onClick={removeChosen}>
            Delete
          </button>
        </div>
      )}
    </div>
  );
}
