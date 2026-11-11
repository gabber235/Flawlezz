// Throwaway spike. Transcript in, scratch pad entries out. The model writes
// expressions; mathjs computes them. The model never does arithmetic.
import { create, all } from "mathjs";
import type { Model } from "./model";

const math = create(all);
math.createUnit("bps", "1 b/s", { prefixes: "short" } as any);

export type Entry = {
  name: string;
  label: string;
  expr: string;
  spoken?: string; // a result the learner said out loud, if any
  value?: string;
  error?: string;
  mismatch?: boolean;
};

const SYSTEM = `You are a silent scratch pad. A student is thinking aloud while studying a networking paper.
You receive the transcript so far and the scratch pad so far. Add entries ONLY for calculations or quantities the student is working with right now.

Rules:
- Never compute. Write each step as a mathjs expression with units, e.g. "1500 * 1500 byte", "q_bytes / (100 Mb/s) to ms".
- Units: bits are b (Mb, Gb), bytes are B or byte (kB, MB), rates as Mb/s, time s, ms, us. Spoken "megabit per second" is Mb/s.
- Give every entry a short snake_case name. Later expressions may use earlier names ("that", "the queue delay").
- Add a "to <unit>" suffix choosing a readable unit for results that have units. Plain counts and ratios get no suffix.
- "spoken" is ONLY for a computed result the student says out loud ("that's 22.5 milliseconds" -> "22.5 ms"). Given facts are not spoken results. Otherwise "".
- Never multiply or divide by 8 for bits and bytes: the engine converts B and b itself.
- Counts (packets, intervals) are plain numbers without a unit.
- "to <unit>" only ever appears once, at the very end of an expression.
- When the student asks or implies a question ("how long", "so that's", "how many"), always add the entry that answers it, using earlier names.
- Do not repeat entries already on the pad. If nothing new is being calculated, return no entries. Musing, opinions, and questions without numbers get no entries.`;

const SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["entries"],
  properties: {
    entries: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["name", "label", "expr", "spoken"],
        properties: {
          name: { type: "string" },
          label: { type: "string" },
          expr: { type: "string" },
          spoken: { type: "string" },
        },
      },
    },
  },
};

export class Pad {
  entries: Entry[] = [];
  transcript: string[] = [];
  scope = new Map<string, any>();
  constructor(private model: Model) {}

  async hear(utterance: string) {
    this.transcript.push(utterance);
    const prompt = `Transcript so far:\n${this.transcript.map((t) => `- ${t}`).join("\n")}\n\nScratch pad so far:\n${
      this.entries.map((e) => `${e.name} = ${e.expr}  (${e.value ?? e.error})`).join("\n") || "(empty)"
    }`;
    const { json, ms } = await this.model.generate({ system: SYSTEM, prompt, schema: SCHEMA });
    const added: Entry[] = [];
    for (const raw of json.entries ?? []) {
      const e: Entry = { ...raw, spoken: raw.spoken || undefined };
      try {
        let v;
        try {
          v = math.evaluate(e.expr, this.scope);
        } catch (first) {
          if (!e.expr.includes(" to ")) throw first;
          v = math.evaluate(e.expr.replace(/\s+to\s+[^)]*$/, ""), this.scope); // drop a bad target unit
        }
        this.scope.set(e.name, v);
        e.value = math.format(v, { precision: 4 });
        if (e.spoken) e.mismatch = !agrees(v, e.spoken);
      } catch (err: any) {
        e.error = err.message;
      }
      this.entries.push(e);
      added.push(e);
    }
    return { added, ms };
  }
}

function agrees(v: any, spoken: string) {
  try {
    const s = math.evaluate(spoken.replace(/mbps/i, "Mb/s"));
    const a = typeof v === "number" ? v : v.toNumber(s.formatUnits?.() ?? undefined);
    const b = typeof s === "number" ? s : s.toNumber();
    return Math.abs(a - b) <= Math.abs(b) * 0.02;
  } catch {
    return true; // cannot parse what was said, do not flag
  }
}

export function matches(entries: Entry[], expected: string) {
  const want = math.evaluate(expected);
  return entries.some((e) => {
    if (!e.value) return false;
    try {
      const got = math.evaluate(e.value);
      const a = typeof got === "number" ? got : got.toNumber(want.formatUnits());
      const b = typeof want === "number" ? want : want.toNumber();
      return Math.abs(a - b) <= Math.abs(b) * 0.02;
    } catch {
      return false;
    }
  });
}
