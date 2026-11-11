// Throwaway spike. Live transcript in, the full list of visible sums out.
// Each call returns the complete set of sums that should be on screen now, so
// editing (self correction) and hiding (no longer relevant) are just a new list.
// The model writes mathjs expressions; mathjs computes. The model never does arithmetic.
import { create, all } from "mathjs";

const math = create(all);
try { math.createUnit("EUR"); } catch {}
for (const u of ["euro", "euros", "dollar", "dollars"]) try { math.createUnit(u, "1 EUR"); } catch {}

export type Sum = { id: string; label: string; expr: string; value?: string; error?: string };
export type Usage = { in: number; out: number; cost?: number; provider?: string };
export type Call = { system: string; prompt: string; schema: object };
export interface Model { name: string; generate(c: Call): Promise<{ json: any; ms: number; usage?: Usage }> }

export const SYSTEM = `You keep the "sums" shown above a learner's live speech transcript.
The learner is thinking out loud. The transcript comes from speech recognition: it may contain fillers, stutters, self corrections, recognition errors, and it may stop mid sentence.

Return the COMPLETE list of sums that should be visible right now.
- A sum is one calculation the learner is actually doing or asking for. Write it as a mathjs expression. Never compute the answer yourself.
- Numbers may be words ("twenty seven", "fifteen hundred", "two fifty" = 250, "nineteen eighty four" = 1984 as a year). Write them as digits.
- Self corrections replace what they correct: "27 times 3, no wait, times 4" means 27 * 4 only. Keep the same id and change expr.
- Show a sum as soon as its operands are spoken. The learner does not need to say "equals" or the answer.
- If the transcript stops in the middle of a number or operand ("four hundred and", "divided by"), leave that sum out until it is complete.
- Units: use mathjs units when spoken (m, km, km/h, h, min, s, ms, g, kg, N, B, b, Mb/s). A plain count has no unit. Money: plain number.
- "percent of": 15% of 80 is "15 / 100 * 80". "Three fifths of 120" is "3/5 * 120".
- A later sum may reference an earlier one by its id ("half of that" -> "s1 / 2").
- Keep ids stable across calls for the same sum. Drop a sum when the learner abandons it.
- Talk without a calculation (musing, reading, chapter numbers, dates on their own) gets no sums.
- label: 1 to 4 words saying what the sum is.`;

export const SCHEMA = {
  type: "object", additionalProperties: false, required: ["sums"],
  properties: { sums: { type: "array", items: {
    type: "object", additionalProperties: false, required: ["id", "label", "expr"],
    properties: { id: { type: "string" }, label: { type: "string" }, expr: { type: "string" } },
  } } },
};

export function prompt(transcript: string, current: Sum[]) {
  const pad = current.map((s) => `${s.id}: ${s.label} = ${s.expr}`).join("\n") || "(none)";
  return `Transcript (most recent speech, may end mid sentence):\n"${transcript}"\n\nSums currently visible:\n${pad}`;
}

export function evaluate(raw: { id: string; label: string; expr: string }[]): Sum[] {
  const scope = new Map<string, any>();
  return raw.map((r) => {
    const s: Sum = { id: r.id, label: r.label, expr: r.expr };
    try {
      // "min" is mathjs's minimum function, not minutes; rewrite "45 min" to "45 minute".
      const expr = groupQuantities(r.expr.replace(/[€$]/g, "").replace(/(\d)\s*mins?\b/g, "$1 minute"));
      const v = math.evaluate(expr, scope);
      if (typeof v === "function" || v === undefined) throw new Error("not a value");
      scope.set(r.id, v);
      s.value = math.format(v, { precision: 4 });
    } catch (e: any) { s.error = String(e.message).slice(0, 80); }
    return s;
  });
}

// mathjs binds "12 / 1 h" as (12 / 1) h and "x / 100 Mb/s" as (x / 100 Mb) / s. Wrap every
// "number unit" or "number unit/unit" quantity in parentheses so it acts as one value.
const isUnit = (w: string) => { try { return math.Unit.isValuelessUnit(w); } catch { return false; } };
export function groupQuantities(expr: string) {
  return expr.replace(/(\d+(?:\.\d+)?(?:e[+-]?\d+)?)\s*([A-Za-z]+(?:\^\d)?(?:\s*\/\s*[A-Za-z]+(?:\^\d)?)?)\b/g, (all, n, u) => {
    const parts = u.split("/").map((x: string) => x.trim().replace(/\^\d$/, ""));
    if (parts.every(isUnit)) return `(${n} ${u})`;
    if (isUnit(parts[0])) return `(${n} ${u.split("/")[0].trim()})${u.slice(u.indexOf("/"))}`;  // keep "/ id" outside
    return all;
  });
}

// Does any visible sum equal the expected value (2% tolerance, units converted)?
// strict=false also accepts the right number with its unit left off (a wrong unit still fails).
export function shows(sums: Sum[], expected: string, strict = true) {
  const want = math.evaluate(expected);
  return sums.some((s) => {
    if (!s.value) return false;
    try {
      const got = math.evaluate(s.value);
      const wu = typeof want !== "number", gu = typeof got !== "number";
      if (wu !== gu) {
        if (wu && !strict) return Math.abs(got - want.toNumber()) <= Math.abs(want.toNumber()) * 0.02;
        // Only tolerate a currency unit on an expected plain number (money is written plain in cases).
        if (wu || !String(got.formatUnits()).match(/^(EUR|euros?|dollars?)$/)) return false;
        return Math.abs(got.toNumber() - want) <= Math.abs(want) * 0.02;
      }
      if (wu && !got.equalBase(want)) return false;
      const a = gu ? got.toNumber(want.formatUnits()) : got, b = wu ? want.toNumber() : want;
      return Math.abs(a - b) <= Math.abs(b) * 0.02;
    } catch { return false; }
  });
}
