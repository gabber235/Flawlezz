// Throwaway spike. Reads results/stt-*.jsonl and reports per engine:
//  - tail: wall time when the text first reached its final form minus the end of speech
//    (how long after the learner stops talking the full words are on screen)
//  - gap: median time between partial updates while audio streams
//  - lag: median and p90 of (wall time of a partial minus audio fed so far)
//  - num: numbers transcribed right / numbers spoken (only cases with a `numbers` list)
// End of speech comes from the audio itself (audio/vad.json, stt/vad.py), the same clock for every engine.
// Also writes results/transcripts.json: final text per engine per clip, for the extraction stage.
import { Glob } from "bun";
import { cases } from "./cases";

const norm = (t: string) => t.toLowerCase().replace(/[^\p{L}\p{N}.%]+/gu, " ").replace(/\.(?!\d)/g, "").trim();
const read = async (f: string) => (await Bun.file(f).text()).trim().split("\n").filter(Boolean).map((l) => JSON.parse(l));
const q = (xs: number[], p: number) => { const s = [...xs].sort((a, b) => a - b); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; };
const vad: Record<string, number> = await Bun.file("audio/vad.json").json();
const esc = (x: string) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

export function numbersRight(text: string, spoken: string[][]) {
  const t = text.toLowerCase().replace(/(\d),(\d{3})/g, "$1$2");
  const count = (alts: string[]) => alts.reduce((n, a) => n + (t.match(new RegExp(`(?<![\\p{L}\\d.,])${esc(a.toLowerCase().replace(/,/g, ""))}(?![\\p{L}\\d]|[.,]\\d)`, "gu"))?.length ?? 0), 0);
  const seen = new Map<string, number>();
  let right = 0;
  for (const alts of spoken) {
    const k = alts[0], used = seen.get(k) ?? 0;
    if (count(alts) > used) right++;
    seen.set(k, used + 1);
  }
  return right;
}

const transcripts: Record<string, Record<string, string>> = {};
const rows: any[] = [];
for await (const f of new Glob("results/stt-*.jsonl").scan(".")) {
  const engine = f.replace(/^results\/stt-|\.jsonl$/g, "");
  const apple = engine.includes("apple");
  const events = await read(f);
  const files = [...new Set(events.map((e) => e.file))];
  const tail: number[] = [], gaps: number[] = [], lag: number[] = [];
  let numRight = 0, numTotal = 0;
  for (const file of files) {
    const ev = events.filter((e) => e.file === file && !e.event);
    const finalText = apple ? ev.filter((e) => e.final).map((e) => e.text).join("") : (ev.findLast((e) => e.final) ?? ev.at(-1))?.text ?? "";
    (transcripts[file] ??= {})[engine.replace(/^real-/, "")] = finalText.trim();
    const c = cases.find((x) => file.includes(`/${x.id}.`));
    if (c?.numbers) { numRight += numbersRight(finalText, c.numbers); numTotal += c.numbers.length; }
    const end = vad[file];
    if (end === undefined || !ev.length) continue;
    let shown = "", committed = "", reached: number | undefined;
    const target = norm(finalText);
    for (const e of ev) {
      if (apple) { if (e.final) { committed += e.text; shown = committed; } else shown = committed + e.text; }
      else shown = e.text;
      if (norm(shown) === target) { reached = e.wall; break; }
    }
    if (reached !== undefined) tail.push(reached - end);
    const times = ev.map((e) => e.wall).filter((w, i, a) => i === 0 || w - a[i - 1] > 0.03);
    for (let i = 1; i < times.length; i++) if (times[i] < end) gaps.push(times[i] - times[i - 1]);
    for (const e of ev) lag.push(e.wall - e.fed);
  }
  rows.push({ engine, clips: files.length, tail_p50: q(tail, 0.5), tail_p90: q(tail, 0.9), gap_p50: q(gaps, 0.5), lag_p50: q(lag, 0.5), lag_p90: q(lag, 0.9), numRight, numTotal });
}
rows.sort((a, b) => a.engine.localeCompare(b.engine));
const fmt = (x: number) => (x === undefined ? "  -  " : x.toFixed(2).padStart(6));
console.log("engine".padEnd(28), "clips tail50 tail90  gap50  lag50  lag90   numbers  (seconds; end of speech from audio)");
for (const r of rows) console.log(r.engine.padEnd(28), String(r.clips).padStart(4), fmt(r.tail_p50), fmt(r.tail_p90), fmt(r.gap_p50), fmt(r.lag_p50), fmt(r.lag_p90), r.numTotal ? `  ${r.numRight}/${r.numTotal}` : "");
await Bun.write("results/stt-summary.json", JSON.stringify(rows, null, 2));
await Bun.write("results/transcripts.json", JSON.stringify(transcripts, null, 2));
