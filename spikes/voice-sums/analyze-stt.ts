// Throwaway spike. Reads results/stt-*.jsonl and reports per engine:
//  - first: wall time of the first partial minus the end of the first spoken word
//  - tail: wall time when the text first reached its final form minus the end of the last spoken word
//    (how long after the learner stops talking the full words are on screen)
//  - gap: median time between partial updates while audio streams
//  - lag: median of (wall time of a partial minus audio fed so far): how far text trails the audio
//  - behind: compute still running after the last audio arrived (finishedAt minus audioDone)
// Word end times come from Apple SpeechAnalyzer's own word timestamps on the same files
// (a shared reference clock for every engine).
// Also writes results/transcripts.json: final text per engine per clip, for the extraction stage.
import { Glob } from "bun";

const norm = (t: string) => t.toLowerCase().replace(/[^\p{L}\p{N}.%]+/gu, " ").replace(/\.(?!\d)/g, "").trim();
const read = async (f: string) => (await Bun.file(f).text()).trim().split("\n").filter(Boolean).map((l) => JSON.parse(l));
const q = (xs: number[], p: number) => { const s = [...xs].sort((a, b) => a - b); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; };

// reference word timing per clip from Apple finals
const ref = new Map<string, { firstEnd: number; lastEnd: number }>();
for (const f of ["results/stt-apple-en.jsonl", "results/stt-apple-dict-nl.jsonl"]) {
  const byFile = new Map<string, any[]>();
  for (const e of await read(f)) if (e.final && e.words?.length) byFile.set(e.file, [...(byFile.get(e.file) ?? []), ...e.words]);
  for (const [file, words] of byFile) ref.set(file, { firstEnd: words[0].e, lastEnd: Math.max(...words.map((w: any) => w.e)) });
}

const transcripts: Record<string, Record<string, string>> = {};
const rows: any[] = [];
for await (const f of new Glob("results/stt-*.jsonl").scan(".")) {
  const engine = f.replace(/^results\/stt-|\.jsonl$/g, "");
  const events = await read(f);
  const files = [...new Set(events.map((e) => e.file))];
  const first: number[] = [], tail: number[] = [], gaps: number[] = [], behind: number[] = [], lag: number[] = [];
  for (const file of files) {
    const ev = events.filter((e) => e.file === file && !e.event);
    const done = events.find((e) => e.file === file && e.event === "done");
    // Apple emits finals per segment; the full text is the concatenation of finals.
    const finalText = engine.startsWith("apple")
      ? ev.filter((e) => e.final).map((e) => e.text).join("")
      : (ev.findLast((e) => e.final) ?? ev.at(-1))?.text ?? "";
    (transcripts[file] ??= {})[engine] = finalText.trim();
    const r = ref.get(file);
    if (!r || !ev.length) continue;
    first.push(ev[0].wall - r.firstEnd);
    // running text as the user would see it (Apple: finals so far + current volatile)
    let shown = "", committed = "", reached: number | undefined;
    const target = norm(finalText);
    for (const e of ev) {
      if (engine.startsWith("apple")) { if (e.final) { committed += e.text; shown = committed; } else shown = committed + e.text; }
      else shown = e.text;
      if (norm(shown) === target) { reached = e.wall; break; }
    }
    if (reached !== undefined) tail.push(reached - r.lastEnd);
    // gaps between distinct updates (Apple emits word bursts within a few ms; treat those as one update)
    const times = ev.map((e) => e.wall).filter((w, i, a) => i === 0 || w - a[i - 1] > 0.03);
    for (let i = 1; i < times.length; i++) if (times[i] < r.lastEnd) gaps.push(times[i] - times[i - 1]);
    for (const e of ev) lag.push(e.wall - e.fed);
    if (done) behind.push(done.finishedAt - done.audioDone);
  }
  rows.push({
    engine, clips: files.length,
    first_p50: q(first, 0.5), tail_p50: q(tail, 0.5), tail_p90: q(tail, 0.9), gap_p50: q(gaps, 0.5), lag_p50: q(lag, 0.5), lag_p90: q(lag, 0.9), behind_p50: q(behind, 0.5),
  });
}
rows.sort((a, b) => a.engine.localeCompare(b.engine));
const fmt = (x: number) => (x === undefined ? "  -  " : x.toFixed(2).padStart(6));
console.log("engine".padEnd(22), "clips  first   tail50 tail90  gap50  lag50  lag90  (seconds)");
for (const r of rows) console.log(r.engine.padEnd(22), String(r.clips).padStart(4), fmt(r.first_p50), fmt(r.tail_p50), fmt(r.tail_p90), fmt(r.gap_p50), fmt(r.lag_p50), fmt(r.lag_p90));
await Bun.write("results/stt-summary.json", JSON.stringify(rows, null, 2));
await Bun.write("results/transcripts.json", JSON.stringify(transcripts, null, 2));
