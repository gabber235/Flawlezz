import { useEffect, useLayoutEffect, useRef, useState } from "react";
import type { HeardSum } from "@flawlezz/protocol";
import { followSums, newestSum, type ShownSum } from "./sums.ts";
import { voiceShell } from "./shell.ts";
import "./voice.css";

/**
 * The microphone: starts a spoken turn, and while live sends it. When live its halo follows
 * the shell's level directly on the element, so fifteen updates a second render nothing.
 */
export function MicButton({ live, busy, disabled, onClick }: { live: boolean; busy?: boolean; disabled?: boolean; onClick: () => void }) {
  const button = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (!live) return;
    return voiceShell?.listen((event) => {
      if (event.type === "level") button.current?.style.setProperty("--level", String(Math.min(1, Math.max(0, event.level))));
    });
  }, [live]);

  return (
    <button
      ref={button}
      type="button"
      className="voice-mic"
      data-live={live || undefined}
      data-busy={busy || undefined}
      disabled={disabled}
      onClick={onClick}
      aria-label={live ? "Send what you said" : "Talk"}
      title={live ? "Send what you said" : "Talk instead of typing"}
    >
      <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden>
        <rect x="6" y="1.8" width="6" height="9.4" rx="3" fill="currentColor" />
        <path d="M3.6 8.6a5.4 5.4 0 0 0 10.8 0M9 14v2.4" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" />
      </svg>
    </button>
  );
}

/**
 * The words heard so far, in a window of three lines. When a new line starts, the text glides
 * up from where it was instead of jumping, so the learner sees it keeping up with them.
 */
export function LiveWords({ words, mark, done }: { words: string; mark?: string | undefined; done?: boolean }) {
  const text = useRef<HTMLParagraphElement>(null);
  const height = useRef(0);
  useLayoutEffect(() => {
    const element = text.current;
    if (!element) return;
    const grown = element.offsetHeight - height.current;
    height.current = element.offsetHeight;
    // Only growth glides, and quickly: words arrive twice a second and the newest line must stay in view.
    if (grown <= 0 || height.current === grown) return;
    element.style.transition = "none";
    element.style.transform = `translateY(${grown}px)`;
    void element.offsetHeight;
    element.style.transition = "";
    element.style.transform = "";
  }, [words]);

  return (
    <div className="voice-words" aria-live="polite" data-done={done || undefined}>
      <p ref={text} className="voice-words-text" data-empty={words === "" || undefined}>
        {words ? <Marked words={words} mark={mark} /> : "Listening… tap the microphone again to send"}
      </p>
    </div>
  );
}

/**
 * What the learner said along with an answer they locked: theirs, so on their side, but in the
 * background, since the answer is what counts. Two lines show; the rest opens on a click.
 */
export function SaidBubble({ words }: { words: string }) {
  const text = useRef<HTMLParagraphElement>(null);
  const [open, setOpen] = useState(false);
  const [long, setLong] = useState(false);
  useLayoutEffect(() => {
    const element = text.current;
    if (element && !open) setLong(element.scrollHeight > element.clientHeight + 1);
  }, [words, open]);

  return (
    <div className="voice-said" aria-label="What you said with your answer">
      <p ref={text} className="voice-said-text" data-open={open || undefined}>
        {words}
      </p>
      {(long || open) && (
        <button type="button" className="voice-said-more" onClick={() => setOpen(!open)} aria-expanded={open}>
          {open ? "Show less" : "Show all"}
        </button>
      )}
    </div>
  );
}

/**
 * The sums worked out while the learner talks, just above their words. They pop in, correct
 * themselves in place, and fade when the engine lets them go; the newest one stands out.
 */
export function LiveSums({ sums }: { sums: readonly HeardSum[] }) {
  const [shown, setShown] = useState<readonly ShownSum[]>([]);
  const tick = useRef(0);
  useEffect(() => setShown((current) => followSums(current, sums, ++tick.current)), [sums]);
  const newest = newestSum(shown);

  return (
    <div className="voice-sums" aria-label="Sums">
      {shown.map((item) => (
        <SumChip
          key={item.sum.id}
          sum={item.sum}
          version={item.version}
          newest={item.sum.id === newest}
          leaving={item.leaving}
          onGone={() => setShown((current) => current.filter((s) => s.sum.id !== item.sum.id || !s.leaving))}
        />
      ))}
    </div>
  );
}

/** The sums kept with a spoken message. */
export function SumChips({ sums }: { sums: readonly HeardSum[] }) {
  return (
    <div className="sum-chips">
      {sums.map((sum) => (
        <SumChip key={sum.id} sum={sum} />
      ))}
    </div>
  );
}

function SumChip({ sum, version = 0, newest, leaving, onGone }: { sum: HeardSum; version?: number; newest?: boolean; leaving?: boolean; onGone?: () => void }) {
  return (
    <span
      className="sum-chip"
      data-newest={newest || undefined}
      data-leaving={leaving || undefined}
      onAnimationEnd={(event) => {
        if (event.animationName === "sum-leave") onGone?.();
      }}
    >
      {sum.label && <span className="sum-label">{sum.label}</span>}
      {/* Keyed by version so a correction plays its change once. */}
      <span key={version} className="sum-body" data-corrected={version > 0 || undefined}>
        <span className="sum-expression">{sum.expression}</span>
        <span className="sum-equals">=</span>
        <strong className="sum-value">{sum.value}</strong>
      </span>
    </span>
  );
}

/** The words with the stretch an answer came from marked, where it was said last. */
function Marked({ words, mark }: { words: string; mark?: string | undefined }) {
  const at = mark ? words.lastIndexOf(mark) : -1;
  if (!mark || at < 0) return words;
  return (
    <>
      {words.slice(0, at)}
      <mark className="voice-mark">{mark}</mark>
      {words.slice(at + mark.length)}
    </>
  );
}
