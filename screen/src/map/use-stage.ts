import { useEffect, useState } from "react";

/**
 * How many of `times` (milliseconds since mount) have passed: a choreography in steps. With
 * reduced motion every step has passed at once.
 */
export function useStage(times: readonly number[]): number {
  const [stage, setStage] = useState(0);
  const key = times.join(",");
  useEffect(() => {
    const reduced = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
    if (reduced) {
      setStage(times.length);
      return;
    }
    setStage(0);
    const timers = times.map((time, index) => setTimeout(() => setStage(index + 1), time));
    return () => timers.forEach(clearTimeout);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [key]);
  return stage;
}
