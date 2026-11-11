// Throwaway spike. Instant local "fast path" for plain spoken arithmetic, shown before the model
// replies; the model's reply always replaces it. Handles: A times/x/×/by/keer B, A divided by/over/÷/
// gedeeld door B, A plus B, A minus B, P percent/procent of/van B, A squared; number words (English and
// Dutch); and a self correction that names a new operator or operand ("no wait, times four",
// "nee wacht, keer vier", "wait, by eighteen"). Anything else returns nothing (the model handles it).
import { evaluate, type Sum } from "./sums";

const EN: Record<string, number> = { zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19, twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };
const NL_UNIT: Record<string, number> = { een: 1, twee: 2, drie: 3, vier: 4, vijf: 5, zes: 6, zeven: 7, acht: 8, negen: 9 };
const NL: Record<string, number> = { ...NL_UNIT, nul: 0, tien: 10, elf: 11, twaalf: 12, dertien: 13, veertien: 14, vijftien: 15, zestien: 16, zeventien: 17, achttien: 18, negentien: 19, twintig: 20, dertig: 30, veertig: 40, vijftig: 50, zestig: 60, zeventig: 70, tachtig: 80, negentig: 90 };

// Dutch compounds: "zevenentwintig", "driehonderdzestig", "duizendtweehonderd"
function nlWord(w: string): number | undefined {
  if (w in NL) return NL[w];
  let m = w.match(/^(.*?)duizend(.*)$/);
  if (m) { const a = m[1] ? nlWord(m[1]) : 1, b = m[2] ? nlWord(m[2]) : 0; return a !== undefined && b !== undefined ? a * 1000 + b : undefined; }
  m = w.match(/^(.*?)honderd(.*)$/);
  if (m) { const a = m[1] ? nlWord(m[1]) : 1, b = m[2] ? nlWord(m[2]) : 0; return a !== undefined && b !== undefined ? a * 100 + b : undefined; }
  m = w.match(/^(een|twee|drie|vier|vijf|zes|zeven|acht|negen)(?:en|ën)(twintig|dertig|veertig|vijftig|zestig|zeventig|tachtig|negentig)$/);
  if (m) return NL_UNIT[m[1]] + NL[m[2]];
  return undefined;
}

// Turns number words into digits: "three hundred and sixty" -> "360", "twelve point five" -> "12.5".
export function digitize(text: string): string {
  const toks = text.toLowerCase().replace(/(\d),(\d{3})/g, "$1$2").replace(/-/g, " ").replace(/[×✕]/g, " × ").replace(/÷/g, " ÷ ").replace(/%/g, " percent ").match(/\d+(?:\.\d+)?|[\p{L}]+|[^\s\p{L}\d]/gu) ?? [];
  const out: string[] = [];
  let i = 0;
  while (i < toks.length) {
    let val: number | undefined, cur = 0, total = 0, any = false, j = i;
    for (; j < toks.length; j++) {
      const t = toks[j];
      if (/^\d+(\.\d+)?$/.test(t) && !any) { cur = +t; any = true; continue; }
      if (t === "a" && !any && (toks[j + 1] === "hundred" || toks[j + 1] === "thousand")) { cur = 1; any = true; continue; }
      if (t in EN && any && cur === 0 && total > 0) { cur = EN[t]; continue; }
      if (t in EN) { if (any && cur % 10 === 0 && cur % 100 !== 0 && EN[t] < 10) cur += EN[t]; else if (any && cur >= 100 && cur % 100 === 0) cur += EN[t]; else if (any && EN[t] >= 10 && cur >= 10 && cur < 100) { cur = cur * 100 + EN[t]; } else if (!any) cur = EN[t]; else break; any = true; continue; }
      if (t === "hundred" && any) { cur *= 100; continue; }
      if (t === "thousand" && any) { total += cur * 1000; cur = 0; continue; }
      if (t === "million" && any) { total += cur * 1e6; cur = 0; continue; }
      if (t === "and" && any && toks[j + 1] && (toks[j + 1] in EN) && (cur >= 100 || total > 0)) continue;
      if (t === "and" && any && toks[j + 1] === "a" && toks[j + 2] === "half") { cur += 0.5; j += 2; continue; }
      if (t === "point" && any && toks[j + 1] && (toks[j + 1] in EN || /^\d+$/.test(toks[j + 1]))) {
        let frac = "", k = j + 1;
        while (k < toks.length && (toks[k] in EN && EN[toks[k]] < 10 || /^\d$/.test(toks[k]))) { frac += toks[k] in EN ? EN[toks[k]] : toks[k]; k++; }
        if (frac) { cur = +(`${cur}.${frac}`); j = k - 1; continue; }
      }
      const nl = !any ? nlWord(t) : undefined;
      if (nl !== undefined) { cur = nl; any = true; continue; }
      break;
    }
    if (any) { val = total + cur; out.push(String(val)); i = j; } else { out.push(toks[i]); i++; }
  }
  return out.join(" ");
}

const OPS: [RegExp, string][] = [
  [/^(times|x|×|keer|maal|by|multiplied by)$/, "*"],
  [/^(divided by|over|÷|gedeeld door|delen door)$/, "/"],
  [/^(plus|\+|and then plus)$/, "+"],
  [/^(minus|-|min)$/, "-"],
];
const opOf = (w: string) => OPS.find(([re]) => re.test(w))?.[1];
const CUE = /\b(no wait|wait no|no sorry|no no|no|wait|sorry|nee wacht|nee|wacht|sorry)\b/;

// The fast sum for the transcript so far, or [] when it is not plain arithmetic.
export function fastSums(text: string): Sum[] {
  // multi word operators to single tokens
  const d = digitize(text).replace(/\bdivided by\b/g, "÷").replace(/\bgedeeld door\b/g, "÷").replace(/\bmultiplied by\b/g, "×");
  const toks = d.split(/\s+/).filter((t) => t && !/^[,.?!…:;]$/.test(t) && !/^(um+|uh+|eh+|hmm+|mm+|er+|ehm)$/.test(t));
  const isNum = (t: string) => /^\d+(\.\d+)?$/.test(t);
  let expr: string | undefined;
  let last: { a: string; op: string; b: string } | undefined;
  for (let i = 0; i < toks.length; i++) {
    const t = toks[i];
    // A op B
    if (isNum(t)) {
      const op = opOf(toks[i + 1] ?? ""), b = toks[i + 2];
      if (op && b && isNum(b)) { last = { a: t, op, b }; i += 2; continue; }
      // P percent of B
      if ((toks[i + 1] === "percent" || toks[i + 1] === "procent") && (toks[i + 2] === "of" || toks[i + 2] === "van")) {
        const b2 = toks.slice(i + 3).find(isNum);
        if (b2) { last = { a: `${t} / 100`, op: "*", b: b2 }; i += 3; continue; }
      }
      if (toks[i + 1] === "squared") { last = { a: t, op: "^", b: "2" }; i += 1; continue; }
    }
    // self correction naming a new operator and/or operand: "no wait, times 4", "wait, by 18".
    // Does not advance: a full "A op B" said after the cue is matched next and wins.
    if (last && CUE.test(t)) {
      const rest = toks.slice(i + 1, i + 5);
      const k = rest.findIndex((x, n) => opOf(x) !== undefined && rest[n - 1] !== "not" && rest[n + 1] !== undefined && isNum(rest[n + 1]));
      if (k >= 0 && !(k > 0 && isNum(rest[k - 1]))) {
        let op = opOf(rest[k])!;
        if (rest[k] === "by" && last.op === "/") op = "/";  // "divided by 16, wait, by 18"
        last = { a: last.a, op, b: rest[k + 1] };
      }
    }
  }
  if (last) expr = `${last.a} ${last.op} ${last.b}`;
  return expr ? evaluate([{ id: "fast", label: "", expr }]).filter((s) => s.value) : [];
}

if (import.meta.main) {
  for (const t of process.argv.slice(2)) console.log(t, "=>", digitize(t), "=>", fastSums(t).map((s) => `${s.expr} = ${s.value}`).join("; ") || "(none)");
}
