import { useLayoutEffect, useRef, useState, type FormEvent, type KeyboardEvent } from "react";

interface ComposerProps {
  readonly replying: boolean;
  readonly disabled: boolean;
  /** Sends the text; resolves true when the engine accepted it, so the draft can clear. */
  readonly onSay: (text: string) => Promise<boolean>;
  readonly onStop: () => void;
  /** Files picked with the add button, to add as material. */
  readonly onFiles: (files: File[]) => void;
}

/** The kinds of file the engine can read; the picker offers only these. */
const readable = ".pdf,.txt,.md,.markdown,.csv,.tex,image/png,image/jpeg,image/gif,image/webp";

export function Composer({ replying, disabled, onSay, onStop, onFiles }: ComposerProps) {
  const picker = useRef<HTMLInputElement>(null);
  const [draft, setDraft] = useState("");
  const [sending, setSending] = useState(false);
  const input = useRef<HTMLTextAreaElement>(null);
  const canSend = draft.trim() !== "" && !replying && !disabled && !sending;

  useLayoutEffect(() => {
    const element = input.current;
    if (!element) return;
    element.style.height = "auto";
    element.style.height = `${Math.min(element.scrollHeight, 180)}px`;
  }, [draft]);

  async function submit(event?: FormEvent) {
    event?.preventDefault();
    if (!canSend) return;
    setSending(true);
    const accepted = await onSay(draft.trim());
    setSending(false);
    if (accepted) setDraft("");
    input.current?.focus();
  }

  function onKeyDown(event: KeyboardEvent<HTMLTextAreaElement>) {
    if (event.key === "Enter" && !event.shiftKey && !event.nativeEvent.isComposing) void submit(event);
  }

  return (
    <form className="composer" onSubmit={submit}>
      <button type="button" className="composer-add" disabled={disabled} onClick={() => picker.current?.click()} aria-label="Add material" title="Add a PDF, notes or a picture">
        <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden>
          <path d="M9 3v12M3 9h12" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" />
        </svg>
      </button>
      <input
        ref={picker}
        type="file"
        accept={readable}
        multiple
        hidden
        onChange={(event) => {
          const files = [...(event.target.files ?? [])];
          event.target.value = "";
          if (files.length > 0) onFiles(files);
        }}
      />
      <textarea
        ref={input}
        className="composer-input"
        rows={1}
        value={draft}
        placeholder="Type, or drop in a file"
        aria-label="Message to the tutor"
        onChange={(event) => setDraft(event.target.value)}
        onKeyDown={onKeyDown}
        autoFocus
      />
      {replying ? (
        <button type="button" className="press-button press-quiet" onClick={onStop}>
          Stop
        </button>
      ) : (
        <button type="submit" className="press-button" disabled={!canSend}>
          Send
        </button>
      )}
    </form>
  );
}
