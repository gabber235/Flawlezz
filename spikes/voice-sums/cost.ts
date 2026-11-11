// Throwaway spike. Cost per hour of continuous talking, for the extraction model and online STT.
// Extraction: calls per second of speech come from the measured eager replays (results/eager-*.json);
// tokens per call come from the measured extraction runs (results/extract-ref-*.json); prices are the
// OpenRouter list prices fetched now. Two rates are shown:
//   eager:  call on every partial transcript change (what the eager replay measured)
//   gated:  only call when the recent words contain a number or a correction (the share of talk that
//           does is an ASSUMPTION, shown as GATE_SHARE, default 0.25; not measured)
// Online STT prices are published per hour rates (sources in README), not measured here.
import { Glob } from "bun";
const GATE_SHARE = Number(process.env.GATE_SHARE ?? 0.25);
const prices: Record<string, { prompt: number; completion: number }> = {};
for (const m of (await (await fetch("https://openrouter.ai/api/v1/models")).json()).data) prices[m.id] = { prompt: +m.pricing.prompt, completion: +m.pricing.completion };

// calls per second of speech, from all serial eager runs
let calls = 0, speech = 0;
const clipSeconds = new Map((await Bun.file("audio/index.json").json()).map((c: any) => [c.file, c.seconds]));
for await (const f of new Glob("results/eager-*.json").scan(".")) {
  if (f.includes("overlap")) continue;  // serial policy only (the recommended one)
  const { out } = await Bun.file(f).json();
  for (const r of out) { calls += r.calls.length; speech += (clipSeconds.get(r.file) as number) ?? 0; }
}
const perSec = calls / speech;
console.log(`eager calls: ${calls} over ${speech.toFixed(0)} s of speech = ${perSec.toFixed(2)} calls/s = ${Math.round(perSec * 3600)} calls/hour; gated share ${GATE_SHARE} (assumed)\n`);

const rows: any[] = [];
for await (const f of new Glob("results/extract-ref-openrouter_*.json").scan(".")) {
  const { summary } = await Bun.file(f).json();
  const id = summary.model.replace("openrouter:", "");
  const p = prices[id];
  const perCall = summary.tokIn * p.prompt + summary.tokOut * p.completion;
  rows.push({ model: id, tokIn: summary.tokIn, tokOut: summary.tokOut, perCall, eagerHour: perCall * perSec * 3600, gatedHour: perCall * perSec * 3600 * GATE_SHARE, measuredPerCall: summary.costPerCall });
}
rows.sort((a, b) => a.eagerHour - b.eagerHour);
console.log("model".padEnd(36), "in   out   $/call     $/h eager  $/h gated  (measured $/call)");
for (const r of rows) console.log(r.model.padEnd(36), String(r.tokIn).padStart(4), String(r.tokOut).padStart(4), r.perCall.toFixed(6), r.eagerHour.toFixed(3).padStart(9), r.gatedHour.toFixed(3).padStart(9), `  (${r.measuredPerCall?.toFixed(6)})`);
await Bun.write("results/cost.json", JSON.stringify({ callsPerSecond: perSec, gateShare: GATE_SHARE, rows }, null, 2));
