import type { CodeSetup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { device } from "../phone/link.ts";

/** Running code: turn it on (a download), watch it get ready, see and clear the languages it keeps. */
export function CodeSettings({ client, code }: { client: EngineClient; code: CodeSetup }) {
  const where = device === "phone" ? "your Mac" : "this Mac";
  const send = (type: "turn-on-code" | "turn-off-code" | "clear-code-languages") => void client.send({ type });

  if (code.status === "unavailable") {
    return (
      <div className="settings-group">
        <p className="settings-lead">Code can't run on {where}: {code.reason}.</p>
      </div>
    );
  }

  return (
    <>
      <div className="settings-group">
        <div className="settings-row">
          <div className="settings-row-text">
            <p className="settings-row-title">Run code on {where}</p>
            <p className="settings-row-note">The tutor can open workspaces for you and work things out in code. It runs in a sealed Linux machine with no network.</p>
          </div>
          {code.status === "off" && (
            <button type="button" className="press-button" onClick={() => send("turn-on-code")}>
              Turn on
            </button>
          )}
          {code.status === "ready" && !code.builtHere && (
            <button type="button" className="text-button" onClick={() => send("turn-off-code")}>
              Turn off
            </button>
          )}
          {code.status === "ready" && <span className="settings-on">On</span>}
        </div>
        {code.status === "off" && <p className="settings-row-note settings-fine">Turning it on downloads {megabytes(code.downloadBytes)}.</p>}
        {code.status === "off" && code.problem && (
          <p className="settings-problem" role="alert">
            {code.problem}
          </p>
        )}
        {code.status === "downloading" && (
          <div className="settings-progress-row">
            <div className="settings-progress" role="progressbar" aria-label="Getting it ready" aria-valuemin={0} aria-valuemax={code.total} aria-valuenow={code.done}>
              <div className="settings-progress-fill" style={{ transform: `scaleX(${code.total > 0 ? code.done / code.total : 0})` }} />
            </div>
            <span className="settings-row-note">
              {megabytes(code.done, false)} of {megabytes(code.total)}
            </span>
            <button type="button" className="text-button" onClick={() => send("turn-off-code")}>
              Cancel
            </button>
          </div>
        )}
        {code.status === "ready" && code.builtHere && <p className="settings-row-note settings-fine">Using the runner built in this checkout.</p>}
      </div>

      {code.status === "ready" && (
        <div className="settings-group">
          <div className="settings-row">
            <div className="settings-row-text">
              <p className="settings-row-title">Languages</p>
              <p className="settings-row-note">{code.languages.length === 0 ? "Each language downloads the first time it runs." : "Kept after their first run, so the next one starts at once."}</p>
            </div>
            {code.languages.length > 0 && (
              <button type="button" className="text-button" onClick={() => send("clear-code-languages")}>
                Clear {megabytes(code.languages.reduce((sum, language) => sum + language.bytes, 0))}
              </button>
            )}
          </div>
          {code.languages.length > 0 && (
            <ul className="settings-chips">
              {code.languages.map((language) => (
                <li key={language.image}>
                  <span className="settings-chip-name">{languageName(language.image)}</span>
                  <span className="settings-chip-size">{megabytes(language.bytes)}</span>
                </li>
              ))}
            </ul>
          )}
        </div>
      )}
    </>
  );
}

/** One line for the settings rail. */
export function codeStatus(code: CodeSetup): string {
  switch (code.status) {
    case "unavailable":
      return "Not on this computer";
    case "off":
      return "Off";
    case "downloading":
      return `Getting ready, ${Math.round((code.done / Math.max(1, code.total)) * 100)}%`;
    case "ready":
      return code.languages.length === 0 ? "On" : `On, ${code.languages.length} ${code.languages.length === 1 ? "language" : "languages"}`;
  }
}

/** `python:3.13-slim` reads as python 3.13; a registry path keeps only its last part. */
function languageName(image: string): string {
  const [name = image, tag] = image.split("/").at(-1)!.split(/[:@]/);
  const version = tag?.match(/^\d+(\.\d+)*/)?.[0];
  return version ? `${name} ${version}` : name;
}

function megabytes(bytes: number, unit = true): string {
  const mb = bytes / 1_000_000;
  const text = mb >= 1000 ? `${(mb / 1000).toFixed(1)} GB` : `${mb < 10 ? mb.toFixed(1) : Math.round(mb)} MB`;
  return unit ? text : text.replace(/ (MB|GB)$/, "");
}
