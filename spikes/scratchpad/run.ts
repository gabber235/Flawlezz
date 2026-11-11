// Throwaway spike. Usage: bun run.ts claude-cli[:model] | openrouter:<model>
import { cases } from "./cases";
import { Pad, matches } from "./pad";
import { claudeCli, ollama, openRouter, type Model } from "./model";

const arg = process.argv[2] ?? "claude-cli:haiku";
const [kind, ...rest] = arg.split(":");
const model: Model = kind === "openrouter" ? openRouter(rest.join(":")) : kind === "ollama" ? ollama(rest.join(":")) : claudeCli(rest[0] || "haiku");
const only = process.argv[3];

const latencies: number[] = [];
let pass = 0;
const report: any[] = [];
const selected = cases.filter((c) => !only || c.id === only);

const runCase = async (c: (typeof cases)[number]) => {
    const pad = new Pad(model);
    for (const u of c.say) {
      try {
        const { ms } = await pad.hear(u);
        latencies.push(ms);
      } catch (e: any) {
        pad.entries.push({ name: "ERROR", label: "", expr: "", error: e.message.slice(0, 200) });
      }
    }
    const hits = c.expect.filter((x) => matches(pad.entries, x));
    let ok = hits.length === c.expect.length;
    if (c.none) ok = pad.entries.length === 0;
    if (c.wrongSpoken) ok = ok && pad.entries.some((e) => e.mismatch);
    if (ok) pass++;
    report.push({ id: c.id, ok, missing: c.expect.filter((x) => !hits.includes(x)), entries: pad.entries });
};
if (process.env.SEQ) for (const c of selected) await runCase(c);
else await Promise.all(selected.map(runCase));

report.sort((a, b) => a.id.localeCompare(b.id));
for (const r of report) {
  console.log(`${r.ok ? "PASS" : "FAIL"} ${r.id}${r.missing.length ? `  missing: ${r.missing.join(", ")}` : ""}`);
  if (!r.ok || process.env.VERBOSE)
    for (const e of r.entries) console.log(`     ${e.name} = ${e.expr} -> ${e.value ?? "ERR " + e.error}${e.spoken ? ` (said ${e.spoken}${e.mismatch ? ", MISMATCH" : ""})` : ""}`);
}
latencies.sort((a, b) => a - b);
const p = (q: number) => Math.round(latencies[Math.min(latencies.length - 1, Math.floor(q * latencies.length))]);
console.log(`\n${model.name}: ${pass}/${selected.length} cases pass; latency per utterance median ${p(0.5)} ms, p90 ${p(0.9)} ms, n=${latencies.length}`);
await Bun.write(`results-${arg.replace(/[^a-z0-9.-]/gi, "_")}.json`, JSON.stringify({ model: model.name, pass, total: selected.length, latencies, report }, null, 2));
