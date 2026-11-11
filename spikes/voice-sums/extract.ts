// Throwaway spike. Final transcript per clip -> one model call -> visible sums -> score.
// Usage: bun extract.ts <model> [source]
//   model: openrouter:<id> | ollama:<id>
//   source: "ref" (the text that was spoken, default) or an STT engine name from results/transcripts.json
// REAL=1 uses only the owner's recordings (audio/real/*.real.wav); otherwise only synthetic clips.
// SEQ=1 runs calls one at a time (needed for local models; latency is per call either way).
import { cases } from "./cases";
import { SYSTEM, SCHEMA, prompt, evaluate, shows, type Sum, type Usage } from "./sums";
import { pick } from "./models";

const model = pick(process.argv[2]);
const source = process.argv[3] ?? "ref";
const transcripts = source === "ref" ? {} : await Bun.file("results/transcripts.json").json();

type Job = { id: string; clip: string; text: string };
const jobs: Job[] = [];
for (const c of cases) {
  if (source === "ref") jobs.push({ id: c.id, clip: "ref", text: c.say });
  else for (const [file, by] of Object.entries<any>(transcripts))
    if (file.includes(`/${c.id}.`) && by[source] !== undefined && file.includes(".real.") === !!process.env.REAL) jobs.push({ id: c.id, clip: file, text: by[source] });
}

const out: any[] = [];
const run = async (j: Job) => {
  const c = cases.find((x) => x.id === j.id)!;
  let sums: Sum[] = [], ms = NaN, usage: Usage | undefined, error: string | undefined;
  try {
    const r = await model.generate({ system: SYSTEM, prompt: prompt(j.text, []), schema: SCHEMA });
    sums = evaluate(r.json.sums ?? []); ms = r.ms; usage = r.usage;
  } catch (e: any) { error = String(e.message).slice(0, 200); }
  const missing = c.expect.filter((x) => !shows(sums, x, false));
  const unitMissing = c.expect.filter((x) => shows(sums, x, false) && !shows(sums, x));
  const wrong = (c.forbid ?? []).filter((x) => shows(sums, x));
  const ok = !error && (c.none ? sums.length === 0 : missing.length === 0 && wrong.length === 0);
  out.push({ ...j, ok, strictOk: ok && unitMissing.length === 0, unitMissing, missing, wrong, error, ms, usage, sums });
};
if (process.env.SEQ || model.name.startsWith("ollama")) for (const j of jobs) await run(j);
else { const pool = [...jobs]; await Promise.all(Array.from({ length: 6 }, async () => { while (pool.length) await run(pool.shift()!); })); }

out.sort((a, b) => (a.id + a.clip).localeCompare(b.id + b.clip));
for (const r of out.filter((r) => !r.ok))
  console.log(`FAIL ${r.id} ${r.clip.replace("audio/", "")} "${r.text}"${r.missing.length ? ` missing ${r.missing}` : ""}${r.wrong.length ? ` WRONG ${r.wrong}` : ""}${r.error ? ` ${r.error}` : ""}\n     ${r.sums.map((s: Sum) => `${s.expr} -> ${s.value ?? "ERR"}`).join(" | ") || "(empty)"}`);
const ms = out.map((r) => r.ms).filter((x) => !isNaN(x)).sort((a, b) => a - b);
const q = (p: number) => Math.round(ms[Math.min(ms.length - 1, Math.floor(p * ms.length))]);
const tok = (k: "in" | "out") => Math.round(out.reduce((s, r) => s + (r.usage?.[k] ?? 0), 0) / out.length);
const cost = out.reduce((s, r) => s + (r.usage?.cost ?? 0), 0) / out.length;
const pass = out.filter((r) => r.ok).length;
const wrongStay = out.filter((r) => r.wrong.length).length;
const strictPass = out.filter((r) => r.strictOk).length;
const summary = { model: model.name, source, pass, strictPass, total: out.length, wrongStay, p50: q(0.5), p90: q(0.9), tokIn: tok("in"), tokOut: tok("out"), costPerCall: cost, load: (await Bun.$`uptime`.text()).trim().split(/load averages?:/)[1]?.trim() ?? "" };
console.log(JSON.stringify(summary));
await Bun.write(`results/extract-${process.env.REAL ? "real-" : ""}${source}-${process.argv[2].replace(/[^a-z0-9.-]/gi, "_")}.json`, JSON.stringify({ summary, out }, null, 2));
