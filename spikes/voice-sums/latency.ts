// Throwaway spike. Latency measured from the end of the LAST NUMBER spoken (the moment a learner who
// keeps talking expects the sum), not from the end of speech. The time a number ends comes from Apple's
// word timestamps on the same clip (SpeechTranscriber for English, DictationTranscriber for Dutch).
// For every eager result file: time from last number to the first right screen (that stays right), and
// where that time went: stt (number end -> text containing it reached the app), wait (text -> call sent),
// call (sent -> reply on screen).
// Usage: bun latency.ts [glob]   default results/eager-*.json
import { Glob } from "bun";
const NUMWORD = /\d|^(zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand|million|half|een|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|twaalf|vijftien|twintig|tachtig|honderd)/i;
const numEnd = new Map<string, number>();
for (const f of ["results/stt-apple-en.jsonl", "results/stt-apple-dict-nl.jsonl", "results/stt-real-apple-en.jsonl", "results/stt-real-apple-dict-nl.jsonl"]) {
  for (const l of (await Bun.file(f).text()).trim().split("\n")) {
    const e = JSON.parse(l);
    if (!e.final || !e.words) continue;
    for (const w of e.words) if (NUMWORD.test(w.w.trim().replace(/^[^\p{L}\d]+/u, ""))) numEnd.set(e.file, Math.max(numEnd.get(e.file) ?? 0, w.e));
  }
}
const vad: Record<string, number> = await Bun.file("audio/vad.json").json();
const q = (xs: number[], p: number) => { const s = [...xs].sort((a, b) => a - b); return s.length ? Math.round(s[Math.min(s.length - 1, Math.floor(p * s.length))]) : null; };
const rows: any[] = [];
for await (const f of new Glob(process.argv[2] ?? "results/eager-*.json").scan(".")) {
  const { summary, out } = await Bun.file(f).json();
  let fromFast = 0;
  const right: number[] = [], stt: number[] = [], wait: number[] = [], call: number[] = [];
  for (const r of out) {
    const t = numEnd.get(r.file);
    if (t === undefined || r.rightAfterSpeechMs === null || r.id === "musing" || r.id === "musing-numbers") continue;
    // first right screen = the one whose time matches rightAfterSpeech (eager.ts stores it relative to speech end)
    const target = vad[r.file] * 1000 + r.rightAfterSpeechMs;
    const firstRight = r.screens.find((s: any) => s.textAt !== undefined && Math.abs(s.at - target) < 2);
    if (!firstRight) continue;
    right.push(firstRight.at - t * 1000);
    if (firstRight.exprs?.some((e: string) => e.startsWith("fast:"))) fromFast++;
    stt.push(firstRight.textAt - t * 1000); wait.push(firstRight.sentAt - firstRight.textAt); call.push(firstRight.at - firstRight.sentAt);
  }
  rows.push({ file: f.replace("results/eager-", "").replace(".json", ""), n: right.length, p50: q(right, 0.5), p90: q(right, 0.9), fromFast, stt: q(stt, 0.5), wait: q(wait, 0.5), call: q(call, 0.5) });
}
rows.sort((a, b) => a.file.localeCompare(b.file));
console.log("run".padEnd(72), "n   last number -> right sum p50 / p90 (ms) | median stt  wait  call | fast path first");
for (const r of rows) console.log(r.file.padEnd(72), String(r.n).padStart(3), String(r.p50).padStart(8), String(r.p90).padStart(6), " |", String(r.stt).padStart(6), String(r.wait).padStart(5), String(r.call).padStart(5), " |", r.fromFast);
await Bun.write("results/latency.json", JSON.stringify(rows, null, 2));
