import { useEffect, useRef, useState, type ReactNode } from "react";
import type { Library, Setup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelChoice } from "./ModelChoice.tsx";
import { TutorProviders } from "./TutorProviders.tsx";
import { ConfirmButton } from "./Confirm.tsx";
import { SearchSettings } from "../connect/SearchSettings.tsx";
import { VoiceSettings } from "../voice/VoiceSettings.tsx";
import { voiceShell } from "../voice/shell.ts";
import { JuiceSettings } from "../juice/JuiceSettings.tsx";
import { useJuiceSettings } from "../juice/juice.ts";
import { PhoneSettings } from "../phone/PhoneSettings.tsx";
import { macPhones } from "../phone/link.ts";
import { CodeSettings, codeStatus } from "./CodeSettings.tsx";
import { TextSizeSettings } from "../text-size/TextSizeSettings.tsx";
import { sizeName, textSize, useTextSize } from "../text-size/text-size.ts";
import "./settings.css";

export type SectionId = "tutor" | "search" | "voice" | "code" | "phone" | "text" | "celebrations" | "about";

interface SettingsPageProps {
  readonly client: EngineClient;
  readonly setup: Setup;
  readonly library: Library;
  /** The section to open on; a narrow screen otherwise starts at the list. */
  readonly section?: SectionId | undefined;
  readonly onClose: () => void;
}

interface Section {
  readonly id: SectionId;
  readonly name: string;
  /** Its state in a few words, shown under its name in the list. */
  readonly status?: string | undefined;
  readonly intro: string;
  readonly body: ReactNode;
}

/**
 * Every setting in one place: a list of sections, each with its state at a glance, and the
 * open section beside it (on a phone, the list first and the section on its own). Sections
 * this device cannot use are left out.
 */
export function SettingsPage({ client, setup, library, section, onClose }: SettingsPageProps) {
  const { ai, search, code } = setup;
  const juice = useJuiceSettings();
  const size = useTextSize();
  const adopted = library.teaching.filter((change) => change.status.kind === "adopted");
  const using = search.engines.find((engine) => engine.id === search.using);

  const sections: Section[] = [
    {
      id: "tutor",
      name: "Tutor",
      status: ai.model?.name ?? "Pick a model",
      intro: "The model that teaches you, from any AI account you connect.",
      body: (
        <>
          <ModelChoice client={client} ai={ai} role="tutor" />
          <ModelChoice client={client} ai={ai} role="background" />
          <TutorProviders client={client} offered={setup.providers} ai={ai} />
        </>
      ),
    },
    {
      id: "search",
      name: "Web search",
      status: using ? (search.chosen === "auto" ? `Auto (${using.name})` : using.name) : undefined,
      intro: "How the tutor searches the web. Wikipedia and arXiv always work.",
      body: (
        <div className="settings-group">
          <SearchSettings client={client} search={search} layout="page" />
        </div>
      ),
    },
    ...(voiceShell
      ? [
          {
            id: "voice" as const,
            name: "Voice",
            intro: "What turns your voice into words. It runs on this Mac; nothing you say leaves it.",
            body: (
              <div className="settings-group">
                <VoiceSettings layout="page" />
              </div>
            ),
          },
        ]
      : []),
    { id: "code", name: "Code", status: codeStatus(code), intro: "Run real code, in nearly any language, safely on your Mac.", body: <CodeSettings client={client} code={code} /> },
    ...(macPhones
      ? [
          {
            id: "phone" as const,
            name: "Phone",
            intro: "Learn on your phone too. It pairs once, then reaches this Mac wherever you are.",
            body: (
              <div className="settings-group">
                <PhoneSettings layout="page" />
              </div>
            ),
          },
        ]
      : []),
    ...(textSize
      ? [
          {
            id: "text" as const,
            name: "Text size",
            status: sizeName(size),
            intro: "Make everything bigger and easier to read. Kept on this device.",
            body: (
              <div className="settings-group">
                <TextSizeSettings />
              </div>
            ),
          },
        ]
      : []),
    {
      id: "celebrations",
      name: "Celebrations",
      status: `${juice.juice === "full" ? "Full" : "Quiet"}, sound ${juice.sound ? "on" : "off"}`,
      intro: "How a right answer or a finished lesson feels. Kept on this device.",
      body: (
        <div className="settings-group">
          <JuiceSettings />
        </div>
      ),
    },
    {
      id: "about",
      name: "About you",
      status: aboutStatus(library.facts.length, adopted.length),
      intro: "What the tutor keeps about you, and how it agreed to teach you. You can remove any of it.",
      body: (
        <>
          <div className="settings-group">
            <p className="settings-group-title">What the tutor remembers</p>
            {library.facts.length === 0 ? (
              <p className="settings-row-note">Nothing yet. It keeps things like your exam date when you tell it.</p>
            ) : (
              <ul className="settings-list">
                {library.facts.map((fact) => (
                  <li key={fact.id}>
                    <span>{fact.text}</span>
                    <ConfirmButton label="Forget" aria={`Forget: ${fact.text}`} question="Forget this?" onConfirm={() => void client.send({ type: "forget-fact", fact: fact.id })} />
                  </li>
                ))}
              </ul>
            )}
          </div>
          <div className="settings-group">
            <p className="settings-group-title">How the tutor teaches you</p>
            {adopted.length === 0 ? (
              <p className="settings-row-note">No changes yet. It asks before it changes how it teaches.</p>
            ) : (
              <ul className="settings-list">
                {adopted.map((change) => (
                  <li key={change.id}>
                    <span>{change.rule}</span>
                    <ConfirmButton label="Take back" aria={`Take back: ${change.rule}`} question="Take this back?" onConfirm={() => void client.send({ type: "undo-teaching", change: change.id })} />
                  </li>
                ))}
              </ul>
            )}
          </div>
        </>
      ),
    },
  ];

  const [openId, setOpenId] = useState<SectionId | undefined>(section);
  const openIdRef = useRef(openId);
  openIdRef.current = openId;
  const shown = sections.find((s) => s.id === openId);
  const wideShown = shown ?? sections[0]!;
  const close = useRef(onClose);
  close.current = onClose;
  const page = useRef<HTMLDivElement>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const tabs = useRef(new Map<SectionId, HTMLButtonElement>());
  // Where focus goes once the section or the list has rendered: the section's heading, or the row it was opened from.
  const focusNext = useRef<"heading" | SectionId>(undefined);
  const narrow = () => window.matchMedia(narrowQuery).matches;

  const openSection = (id: SectionId) => {
    if (narrow()) focusNext.current = "heading";
    setOpenId(id);
  };
  const back = () => {
    focusNext.current = openId;
    setOpenId(undefined);
  };
  const backRef = useRef(back);
  backRef.current = back;

  useEffect(() => {
    const target = focusNext.current;
    focusNext.current = undefined;
    if (target === "heading") heading.current?.focus({ preventScroll: true });
    else if (target) tabs.current.get(target)?.focus({ preventScroll: true });
  }, [openId]);

  // A modal takes focus while open and hands it back to what opened it.
  useEffect(() => {
    const opener = document.activeElement instanceof HTMLElement ? document.activeElement : undefined;
    if (!page.current?.contains(document.activeElement)) page.current?.focus({ preventScroll: true });
    return () => opener?.focus({ preventScroll: true });
  }, []);

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== "Escape") return;
      // On a phone a section goes back to the list first.
      if (narrow() && openIdRef.current) backRef.current();
      else close.current();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  return (
    <div ref={page} tabIndex={-1} className="settings" role="dialog" aria-modal="true" aria-label="Settings" data-section-open={shown ? true : undefined}>
      <header className="settings-bar" data-tauri-drag-region>
        <button type="button" className="settings-back" onClick={back} aria-label="All settings">
          <svg viewBox="0 0 12 12" aria-hidden>
            <path d="M7.5 2.5L4 6l3.5 3.5" />
          </svg>
        </button>
        <h1 className="settings-title" data-tauri-drag-region>
          <span className="settings-title-all">Settings</span>
          {shown && <span className="settings-title-section">{shown.name}</span>}
        </h1>
        <button type="button" className="settings-close" onClick={onClose} aria-label="Close settings">
          <svg viewBox="0 0 12 12" aria-hidden>
            <path d="M2.5 2.5l7 7M9.5 2.5l-7 7" />
          </svg>
        </button>
      </header>
      <div className="settings-body">
        <nav className="settings-rail" aria-label="Sections">
          {sections.map((s) => (
            <button key={s.id} type="button" className="settings-tab" data-section={s.id} aria-current={wideShown.id === s.id ? "page" : undefined} data-current={shown?.id === s.id || undefined} ref={(node) => void (node ? tabs.current.set(s.id, node) : tabs.current.delete(s.id))} onClick={() => openSection(s.id)}>
              <span className="settings-glyph" aria-hidden>
                {glyphs[s.id]}
              </span>
              <span className="settings-tab-text">
                <span className="settings-tab-name">{s.name}</span>
                {s.status && <span className="settings-tab-status">{s.status}</span>}
              </span>
              <svg className="settings-tab-chevron" viewBox="0 0 12 12" aria-hidden>
                <path d="M4.5 2.5L8 6l-3.5 3.5" />
              </svg>
            </button>
          ))}
        </nav>
        <section className="settings-pane" key={wideShown.id} data-section={wideShown.id} aria-labelledby="settings-heading">
          <div className="settings-pane-head">
            <span className="settings-glyph settings-glyph-big" aria-hidden>
              {glyphs[wideShown.id]}
            </span>
            <div>
              <h2 className="settings-heading" id="settings-heading" ref={heading} tabIndex={-1}>
                {wideShown.name}
              </h2>
              <p className="settings-intro">{wideShown.intro}</p>
            </div>
          </div>
          {wideShown.body}
        </section>
      </div>
    </div>
  );
}

/** Where the list and the section take turns; matches the breakpoint in settings.css. */
const narrowQuery = "(max-width: 720px)";

function aboutStatus(facts: number, rules: number): string {
  const parts = [facts > 0 && `${facts} ${facts === 1 ? "fact" : "facts"}`, rules > 0 && `${rules} ${rules === 1 ? "rule" : "rules"}`].filter(Boolean);
  return parts.length > 0 ? parts.join(", ") : "Nothing kept yet";
}

/** A small mark per section, in its own colour, so the list reads at a glance. */
const glyphs: Record<SectionId, ReactNode> = {
  tutor: (
    <svg viewBox="0 0 20 20">
      <path d="M10 2.5l1.9 4.6 4.6 1.9-4.6 1.9L10 15.5l-1.9-4.6L3.5 9l4.6-1.9z" />
    </svg>
  ),
  search: (
    <svg viewBox="0 0 20 20">
      <circle cx="8.5" cy="8.5" r="5" />
      <path d="M12.5 12.5l4.5 4.5" />
    </svg>
  ),
  voice: (
    <svg viewBox="0 0 20 20">
      <rect x="7" y="2.5" width="6" height="10" rx="3" />
      <path d="M4 9.5a6 6 0 0012 0M10 15.5v2.5" />
    </svg>
  ),
  code: (
    <svg viewBox="0 0 20 20">
      <path d="M7 5L2 10l5 5M13 5l5 5-5 5" />
    </svg>
  ),
  phone: (
    <svg viewBox="0 0 20 20">
      <rect x="5.5" y="2" width="9" height="16" rx="2.5" />
      <path d="M8.5 15h3" />
    </svg>
  ),
  text: (
    <svg viewBox="0 0 20 20">
      <path d="M2.5 16l4-11 4 11M4 12h5M12 16l2.75-7.5L17.5 16M13 13.5h3.5" />
    </svg>
  ),
  celebrations: (
    <svg viewBox="0 0 20 20">
      <path d="M3 17l4.5-11 6.5 6.5z" />
      <path d="M12 3.5v1.5M15.5 5l-1 1M16.5 8.5H15" />
    </svg>
  ),
  about: (
    <svg viewBox="0 0 20 20">
      <circle cx="10" cy="7" r="3.5" />
      <path d="M3.5 17.5c1-3.3 3.5-5 6.5-5s5.5 1.7 6.5 5" />
    </svg>
  ),
};
