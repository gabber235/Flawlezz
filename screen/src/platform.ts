import { isTauri } from "@tauri-apps/api/core";

/** Opens a web page in the learner's browser, outside the app. */
export async function openInBrowser(url: string): Promise<void> {
  if (!isTauri()) {
    window.open(url, "_blank", "noopener");
    return;
  }
  const { openUrl } = await import("@tauri-apps/plugin-opener");
  await openUrl(url);
}

/** Brings the app back to the front, for example when a sign in in the browser finished. */
export async function bringToFront(): Promise<void> {
  if (!isTauri()) return window.focus();
  const { getCurrentWindow } = await import("@tauri-apps/api/window");
  await getCurrentWindow().setFocus();
}
