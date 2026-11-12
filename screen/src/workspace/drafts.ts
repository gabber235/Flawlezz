/**
 * Unsent work in a workspace or pad, kept on this device so a reload or a closed pane keeps it.
 * Storage can be missing, full or blocked; a draft then lives only while the pane is open.
 */
export function readDraft<T>(key: string, valid: (saved: unknown) => saved is T): T | undefined {
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(key) ?? "null");
    return valid(saved) ? saved : undefined;
  } catch {
    return undefined;
  }
}

export function saveDraft(key: string, draft: unknown): void {
  try {
    localStorage.setItem(key, JSON.stringify(draft));
  } catch {
    // See above: the draft stays in the pane only.
  }
}
