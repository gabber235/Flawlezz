// Throwaway spike. Eager, self editing sums on PARTIAL transcripts, replayed in real time.
// Replays an STT engine's recorded partial events (results/stt-<engine>.jsonl) at their real wall
// timing. Whenever the visible text changes, the model is called with the latest text and the
// sums now on screen. One call in flight at a time; when it returns, the newest text (if it changed)
// is sent next ("latest wins", stale text is skipped). Each returned list replaces the screen.
// POLICY=overlap instead fires a call on every text change without waiting (at most 3 in flight);
// a reply is shown only if it is newer than the reply on screen.
// Usage: bun eager.ts <model> <stt-engine> [concurrency]
// Records per clip: every screen state with its time, time from end of speech to the right sums,
// spurious values (neither expected, superseded, nor a legit chain step), and wrong sums left at the end.
import { cases } from "./cases";
import { SYSTEM, SCHEMA, prompt, evaluate, shows, type Sum } from "./sums";
import { pick } from "./models";

const model = pick(process.argv[2]);
const engine = process.argv[3] ?? "apple-en";
const conc = Number(process.argv[4] ?? (model.name.startsWith("ollama") ? 1 : 6));
const lines = (f: string) => Bun.file(f).text().then((t) => t.trim().split("\n").filter(Boolean).map((l) => JSON.parse(l)));
const events = await lines(`results/stt-${engine}.jsonl`);
const refFile = engine.endsWith("-nl") ? "results/stt-apple-dict-nl.jsonl" : "results/stt-apple-en.jsonl";
const speechEnd = new Map<string, number>();
for (const e of await lines(refFile)) if (e.final && e.words?.length) speechEnd.set(e.file, Math.max(speechEnd.get(e.file) ?? 0, ...e.words.map((w: any) => w.e)));

const sleep = (ms: number) => new Promise((r) => setTimeout(r, Math.max(0, ms)));
const isApple = engine.startsWith("apple");

async function replay(file: string) {
  const c = cases.find((x) => file.includes(`/${x.id}.`))!;
  const ev = events.filter((e) => e.file === file && !e.event);
  // the text a user would see after each event
  let committed = "";
  const timeline = ev.map((e) => {
    let text: string;
    if (isApple) { if (e.final) { committed += e.text; text = committed; } else text = committed + e.text; }
    else text = e.text;
    return { at: e.wall * 1000, text: text.trim() };
  });
  const t0 = performance.now();
  const now = () => performance.now() - t0;
  let latest = "", sent = "", screen: Sum[] = [];
  const screens: { at: number; values: string[]; text?: string; exprs?: string[] }[] = [];
  const calls: number[] = [];
  let inFlight: Promise<void> | null = null;
  let seq = 0, shownSeq = 0, open = 0;
  const pending = new Set<Promise<void>>();
  const fireOverlap = () => {
    if (!latest || latest === sent || open >= 3) return;
    sent = latest;
    const text = latest, my = ++seq;
    open++;
    const p: Promise<void> = (async () => {
      try {
        const r = await model.generate({ system: SYSTEM, prompt: prompt(text, screen), schema: SCHEMA });
        calls.push(r.ms);
        if (my > shownSeq) {
          shownSeq = my;
          screen = evaluate(r.json.sums ?? []);
          screens.push({ at: now(), text, values: screen.map((s) => s.value ?? `ERR(${s.expr})`), exprs: screen.map((s) => s.expr) });
        }
      } catch (e: any) { screens.push({ at: now(), values: [`CALLFAIL ${String(e.message).slice(0, 60)}`] }); }
      open--; pending.delete(p); fireOverlap();
    })();
    pending.add(p);
  };
  const overlap = process.env.POLICY === "overlap";
  const fire = () => {
    if (overlap) return fireOverlap();
    if (inFlight || !latest || latest === sent) return;
    sent = latest;
    const text = latest;
    inFlight = (async () => {
      try {
        const r = await model.generate({ system: SYSTEM, prompt: prompt(text, screen), schema: SCHEMA });
        calls.push(r.ms);
        screen = evaluate(r.json.sums ?? []);
        screens.push({ at: now(), text, values: screen.map((s) => s.value ?? `ERR(${s.expr})`), exprs: screen.map((s) => s.expr) });
      } catch (e: any) { screens.push({ at: now(), values: [`CALLFAIL ${String(e.message).slice(0, 60)}`] }); }
      inFlight = null;
      fire();
    })();
  };
  for (const step of timeline) {
    await sleep(step.at - now());
    latest = step.text;
    fire();
  }
  while (inFlight) await inFlight;
  while (pending.size) await Promise.all([...pending]);

  const end = (speechEnd.get(file) ?? timeline.at(-1)!.at / 1000) * 1000;
  const asSums = (vals: string[]) => vals.map((v) => ({ id: "", label: "", expr: "", value: v.startsWith("ERR") || v.startsWith("CALL") ? undefined : v }));
  const good = (vals: string[]) => (c.none ? vals.length === 0 : c.expect.every((x) => shows(asSums(vals), x, false)) && !(c.forbid ?? []).some((x) => shows(asSums(vals), x)));
  const finalVals = screens.at(-1)?.values ?? [];
  const finalOk = good(finalVals);
  // first moment the screen became (and stayed) right
  let rightAt: number | undefined;
  for (let i = screens.length - 1; i >= 0 && good(screens[i].values); i--) rightAt = screens[i].at;
  const legit = [...c.expect, ...(c.forbid ?? []), ...(c.alsoOk ?? [])];
  const spurious = new Set<string>();
  for (const s of screens) for (const v of s.values) if (!legit.some((x) => shows(asSums([v]), x, false))) spurious.add(v);
  // how long any spurious value was on screen (until the next screen state, or 0 if it was the last)
  let spuriousMs = 0;
  screens.forEach((s, i) => {
    if (i + 1 < screens.length && s.values.some((v) => spurious.has(v))) spuriousMs += screens[i + 1].at - s.at;
  });
  const wrongLeft = (c.forbid ?? []).filter((x) => shows(asSums(finalVals), x));
  return {
    file, id: c.id, finalOk, wrongLeft, spurious: [...spurious], spuriousMs: Math.round(spuriousMs), changes: screens.length,
    rightAfterSpeechMs: rightAt === undefined ? null : Math.round(rightAt - end),
    calls, screens: screens.map((s) => ({ ...s, at: Math.round(s.at) })), timeline,
  };
}

const files = [...new Set(events.map((e) => e.file))].filter((f) => cases.some((c) => f.includes(`/${c.id}.`)));
const out: any[] = [];
const pool = [...files];
await Promise.all(Array.from({ length: conc }, async () => { while (pool.length) out.push(await replay(pool.shift()!)); }));
out.sort((a, b) => a.file.localeCompare(b.file));

const q = (xs: number[], p: number) => { const s = [...xs].sort((a, b) => a - b); return s.length ? Math.round(s[Math.min(s.length - 1, Math.floor(p * s.length))]) : null; };
for (const r of out.filter((r) => !r.finalOk || r.spurious.length))
  console.log(`${r.finalOk ? "ok  " : "FAIL"} ${r.file.replace("audio/", "")}${r.spurious.length ? ` spurious: ${r.spurious.join(", ")}` : ""}${r.wrongLeft.length ? ` WRONG LEFT: ${r.wrongLeft}` : ""}  final: ${r.screens.at(-1)?.values.join(", ") ?? "(none)"}`);
const right = out.map((r) => r.rightAfterSpeechMs).filter((x) => x !== null);
const summary = {
  model: model.name, engine, policy: process.env.POLICY ?? "serial", clips: out.length,
  finalOk: out.filter((r) => r.finalOk).length,
  wrongLeft: out.filter((r) => r.wrongLeft.length).length,
  clipsWithSpurious: out.filter((r) => r.spurious.length).length,
  spuriousStillAtEnd: out.filter((r) => r.screens.at(-1)?.values.some((v: string) => r.spurious.includes(v))).length,
  spuriousMs_p90: q(out.filter((r) => r.spurious.length).map((r) => r.spuriousMs), 0.9),
  rightAfterSpeech_p50: q(right, 0.5), rightAfterSpeech_p90: q(right, 0.9),
  callsPerClip: +(out.reduce((s, r) => s + r.calls.length, 0) / out.length).toFixed(1),
  call_p50: q(out.flatMap((r) => r.calls), 0.5),
  load: (await Bun.$`uptime`.text()).trim().split(/load averages?:/)[1]?.trim(),
};
console.log(JSON.stringify(summary));
await Bun.write(`results/eager-${process.env.POLICY === "overlap" ? "overlap-" : ""}${engine}-${process.argv[2].replace(/[^a-z0-9.-]/gi, "_")}.json`, JSON.stringify({ summary, out }, null, 2));
