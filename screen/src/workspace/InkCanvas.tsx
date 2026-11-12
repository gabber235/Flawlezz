import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { compact, erase, pageWidth, strokePath, type Stroke } from "./ink.ts";

export type InkTool = "pen" | "eraser";

interface InkCanvasProps {
  readonly strokes: readonly Stroke[];
  /** A stroke drawn or strokes erased; called once the pointer lifts. */
  readonly onChange: (strokes: readonly Stroke[]) => void;
  readonly tool: InkTool;
  readonly readOnly: boolean;
  readonly label: string;
}

/** Room left below the lowest ink, in page units, so there is always space to keep writing. */
const roomBelow = 240;

/**
 * A page to write on with a Pencil, a finger or a mouse. The page is `pageWidth` units wide at
 * any size, so writing keeps its place on a phone and on the Mac; it grows downward as the
 * writing does. Once a pen has touched it, fingers no longer draw, so a resting palm leaves no
 * marks.
 */
export function InkCanvas({ strokes, onChange, tool, readOnly, label }: InkCanvasProps) {
  const box = useRef<HTMLDivElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const [size, setSize] = useState({ width: 0, height: 0 });
  const live = useRef<{ id: number; points: number[] } | undefined>(undefined);
  const working = useRef<readonly Stroke[] | undefined>(undefined);
  const penSeen = useRef(false);
  const scale = size.width / pageWidth;
  const lowest = strokes.reduce((low, stroke) => stroke.reduce((l, n, i) => (i % 3 === 1 ? Math.max(l, n) : l), low), 0);
  const height = Math.max(size.height, (lowest + roomBelow) * scale);

  useLayoutEffect(() => {
    const element = box.current!;
    const observer = new ResizeObserver(() => setSize({ width: element.clientWidth, height: element.clientHeight }));
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  const draw = () => {
    const element = canvas.current;
    if (!element || scale === 0) return;
    const ratio = window.devicePixelRatio || 1;
    const context = element.getContext("2d")!;
    context.setTransform(1, 0, 0, 1, 0, 0);
    context.clearRect(0, 0, element.width, element.height);
    context.setTransform(scale * ratio, 0, 0, scale * ratio, 0, 0);
    context.fillStyle = getComputedStyle(element).color;
    for (const stroke of working.current ?? strokes) context.fill(new Path2D(strokePath(stroke)));
    if (live.current) context.fill(new Path2D(strokePath(live.current.points, false)));
  };

  useEffect(draw);

  const at = (event: { clientX: number; clientY: number }) => {
    const rect = canvas.current!.getBoundingClientRect();
    return [(event.clientX - rect.left) / scale, (event.clientY - rect.top) / scale] as const;
  };
  const pressure = (event: PointerEvent) => (event.pointerType === "pen" ? event.pressure || 0.5 : 0.5);

  const down = (event: React.PointerEvent<HTMLCanvasElement>) => {
    if (readOnly || live.current || event.button !== 0) return;
    if (event.pointerType === "pen") penSeen.current = true;
    else if (event.pointerType === "touch" && penSeen.current) return;
    try {
      // Keeps the stroke going when the pen slips past the edge; a pointer that already lifted cannot be captured.
      event.currentTarget.setPointerCapture(event.pointerId);
    } catch {
      // Drawing works without it.
    }
    event.preventDefault();
    const [x, y] = at(event);
    if (tool === "eraser") {
      working.current = erase(strokes, x, y);
      live.current = { id: event.pointerId, points: [] };
    } else {
      live.current = { id: event.pointerId, points: [x, y, pressure(event.nativeEvent)] };
    }
    draw();
  };
  const move = (event: React.PointerEvent<HTMLCanvasElement>) => {
    const stroke = live.current;
    if (!stroke || stroke.id !== event.pointerId) return;
    const events = event.nativeEvent.getCoalescedEvents?.() ?? [event.nativeEvent];
    for (const each of events.length > 0 ? events : [event.nativeEvent]) {
      const [x, y] = at(each);
      if (tool === "eraser") working.current = erase(working.current ?? strokes, x, y);
      else stroke.points.push(x, y, pressure(each));
    }
    draw();
  };
  const up = (event: React.PointerEvent<HTMLCanvasElement>) => {
    const stroke = live.current;
    if (!stroke || stroke.id !== event.pointerId) return;
    live.current = undefined;
    const erased = working.current;
    working.current = undefined;
    if (tool === "eraser") {
      if (erased && erased.length !== strokes.length) onChange(erased);
    } else if (stroke.points.length > 0) {
      onChange([...strokes, compact(stroke.points)]);
    }
    draw();
  };

  const ratio = typeof window === "undefined" ? 1 : window.devicePixelRatio || 1;
  return (
    <div ref={box} className="ink" data-tool={tool} data-read-only={readOnly || undefined} style={{ "--rule": `${64 * scale}px` } as React.CSSProperties}>
      <canvas
        ref={canvas}
        className="ink-canvas"
        role="img"
        aria-label={label}
        width={Math.round(size.width * ratio)}
        height={Math.round(height * ratio)}
        style={{ width: size.width, height }}
        onPointerDown={down}
        onPointerMove={move}
        onPointerUp={up}
        onPointerCancel={up}
      />
    </div>
  );
}
