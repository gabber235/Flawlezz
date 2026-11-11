/** Three breathing dots for something on its way. `label` is what a screen reader hears. */
export function TypingDots({ label }: { label: string }) {
  return (
    <span className="typing" role="status" aria-label={label}>
      <i />
      <i />
      <i />
    </span>
  );
}
