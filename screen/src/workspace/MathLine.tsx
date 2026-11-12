import { useEffect, useRef } from "react";
import { MathfieldElement } from "mathlive";
import "mathlive/fonts.css";

// The fonts come in through the stylesheet above, bundled with the app; nothing is fetched at run time.
MathfieldElement.fontsDirectory = null;
MathfieldElement.soundsDirectory = null;

interface MathLineProps {
  /** LaTeX. */
  readonly value: string;
  readonly label: string;
  readonly readOnly: boolean;
  readonly onChange: (latex: string) => void;
  /** Enter: the learner wants the next line. */
  readonly onEnter: () => void;
  /** Backspace on an empty line. */
  readonly onRemove: () => void;
  /** An arrow key went past the start or end of the line. */
  readonly onLeave: (direction: "up" | "down") => void;
  /** Gives the field to the pad, so it can move focus between lines. */
  readonly fieldRef: (field: MathfieldElement | null) => void;
}

/**
 * One line of the pad: a MathLive field, typed as formulas (a fraction with /, a power with ^),
 * with MathLive's own keyboard on a touch screen. The field is made here rather than in JSX, so
 * its properties are set directly.
 */
export default function MathLine({ value, label, readOnly, onChange, onEnter, onRemove, onLeave, fieldRef }: MathLineProps) {
  const host = useRef<HTMLDivElement>(null);
  const field = useRef<MathfieldElement>(null);
  const latest = useRef({ onChange, onEnter, onRemove, onLeave });
  latest.current = { onChange, onEnter, onRemove, onLeave };

  useEffect(() => {
    const element = new MathfieldElement();
    element.className = "math-line-field";
    // Most properties need the field in the page first.
    host.current!.append(element);
    element.menuItems = [];
    element.smartFence = true;
    element.value = value;
    element.addEventListener("input", () => latest.current.onChange(element.value));
    element.addEventListener(
      "keydown",
      (event) => {
        if (event.key === "Enter" && !event.shiftKey && !event.metaKey) {
          event.preventDefault();
          event.stopPropagation();
          latest.current.onEnter();
        } else if (event.key === "Backspace" && element.value === "") {
          event.preventDefault();
          latest.current.onRemove();
        }
      },
      { capture: true },
    );
    element.addEventListener("move-out", (event) => {
      const direction = event.detail.direction;
      if (direction === "upward" || direction === "backward") latest.current.onLeave("up");
      if (direction === "downward" || direction === "forward") latest.current.onLeave("down");
      event.preventDefault();
    });
    field.current = element;
    fieldRef(element);
    return () => {
      fieldRef(null);
      element.remove();
    };
    // The field lives as long as the line; value and readOnly are kept in step below.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (field.current && field.current.value !== value) field.current.value = value;
  }, [value]);

  useEffect(() => {
    if (!field.current) return;
    field.current.readOnly = readOnly;
    field.current.setAttribute("aria-label", label);
  }, [readOnly, label]);

  return <div ref={host} className="math-line" />;
}
