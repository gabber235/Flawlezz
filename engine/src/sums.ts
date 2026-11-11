import type { Tool, ToolCall } from "@earendil-works/pi-ai";
import type { HeardSum, Listening } from "@flawlezz/protocol";
import { all, create } from "mathjs";
import Type from "typebox";
import { Compile } from "typebox/compile";
import type { AssistantMessage, TutorModel } from "./model.ts";

/**
 * Sums worked out while the learner talks. A model only turns the words into mathjs
 * expressions; mathjs computes, so a model never does arithmetic. Plain spoken arithmetic is
 * also read locally, which shows a sum before any model replies.
 */

const math = create(all!);
// Model output is evaluated, so nothing in an expression may change the calculator itself.
const refuse = () => {
  throw new Error("not available in sums");
};
const limited = Object.fromEntries(["import", "createUnit", "evaluate", "parse", "compile", "simplify", "derivative", "resolve", "reviver", "chain"].map((name) => [name, refuse]));
const evaluateExpression = math.evaluate.bind(math);
const isUnit = (word: string) => {
  try {
    return math.Unit.isValuelessUnit(word);
  } catch {
    return false;
  }
};
math.import(limited, { override: true });

/** A sum as a model or the local reader writes it, before it is computed. */
export interface WrittenSum {
  readonly id: string;
  readonly expr: string;
  readonly label?: string;
}

/** Computes written sums in order; a later sum may use an earlier one's id. Sums that do not compute are left out. */
export function computeSums(written: readonly WrittenSum[]): HeardSum[] {
  const scope = new Map<string, unknown>();
  const shown = new Map<string, string>();
  const sums: HeardSum[] = [];
  for (const { id, expr, label } of written) {
    if (!/^[a-z]\w{0,15}$/i.test(id) || shown.has(id) || expr.length > 200) continue;
    try {
      const money = expr.match(/[€$]/)?.[0];
      const value: unknown = evaluateExpression(prepare(expr), scope);
      if (!(typeof value === "number" && Number.isFinite(value)) && !math.isUnit(value)) continue;
      scope.set(id, value);
      const text = money && typeof value === "number" ? `${money} ${value.toFixed(2)}` : format(value);
      shown.set(id, text);
      sums.push({ id, expression: readable(expr, shown), value: text, ...(label?.trim() ? { label: label.trim() } : {}) });
    } catch {
      // A sum that does not compute (half spoken, misheard) is not shown.
    }
  }
  return sums;
}

function format(value: unknown): string {
  if (typeof value === "number" && Number.isInteger(value) && Math.abs(value) < 1e15) return String(value);
  return math.format(value as number, { precision: 6, lowerExp: -9, upperExp: 15 });
}

/**
 * Fixes found on spoken sums: "min" is mathjs's minimum function, not minutes; mathjs binds
 * "12 / 1 h" as (12 / 1) h and "x / 100 Mb/s" as (x / 100 Mb) / s, so every "number unit"
 * quantity is grouped to act as one value; currency signs are dropped.
 */
function prepare(expr: string): string {
  const plain = expr.replace(/[€$]/g, "").replace(/×/g, "*").replace(/÷/g, "/").replace(/(\d)\s*mins?\b/g, "$1 minute");
  return plain.replace(/(\d+(?:\.\d+)?(?:e[+-]?\d+)?)\s*([A-Za-z]+(?:\^\d)?(?:\s*\/\s*[A-Za-z]+(?:\^\d)?)?)\b/g, (whole, number: string, unit: string) => {
    const parts = unit.split("/").map((part) => part.trim().replace(/\^\d$/, ""));
    if (parts.every(isUnit)) return `(${number} ${unit})`;
    if (isUnit(parts[0]!)) return `(${number} ${unit.split("/")[0]!.trim()})${unit.slice(unit.indexOf("/"))}`;
    return whole;
  });
}

/** The expression as the learner reads it: "27 × 3", with earlier sums by their value. */
function readable(expr: string, shown: ReadonlyMap<string, string>): string {
  return expr
    .replace(/\b[a-z]\w*\b/gi, (word) => shown.get(word) ?? word)
    .replace(/\s*\*\s*/g, " × ")
    .replace(/\s*\/\s*(?=\d|\()/g, " ÷ ")
    .replace(/(?<=[\d)]|\s)\s*([+-])\s*(?=[\d(€$])/g, (_, sign: string) => ` ${sign === "-" ? "−" : "+"} `)
    .replace(/\s+/g, " ")
    .trim();
}

// The local reader: plain arithmetic in English or Dutch, such as "twenty seven times three",
// "fifteen percent of eighty" or "nee wacht, keer vier". Anything else is left to the model.

const english: Readonly<Record<string, number>> = { zero: 0, one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17, eighteen: 18, nineteen: 19, twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };
const dutchDigits: Readonly<Record<string, number>> = { een: 1, twee: 2, drie: 3, vier: 4, vijf: 5, zes: 6, zeven: 7, acht: 8, negen: 9 };
const dutch: Readonly<Record<string, number>> = { ...dutchDigits, nul: 0, tien: 10, elf: 11, twaalf: 12, dertien: 13, veertien: 14, vijftien: 15, zestien: 16, zeventien: 17, achttien: 18, negentien: 19, twintig: 20, dertig: 30, veertig: 40, vijftig: 50, zestig: 60, zeventig: 70, tachtig: 80, negentig: 90 };
const englishValue = (word: string | undefined) => (word !== undefined && Object.hasOwn(english, word) ? english[word] : undefined);

/** Dutch writes numbers as one word: "zevenentwintig", "driehonderdzestig", "duizendtweehonderd". */
function dutchValue(word: string): number | undefined {
  if (Object.hasOwn(dutch, word)) return dutch[word];
  for (const [name, size] of [["duizend", 1000], ["honderd", 100]] as const) {
    const at = word.indexOf(name);
    if (at < 0) continue;
    const times = at > 0 ? dutchValue(word.slice(0, at)) : 1;
    const rest = word.slice(at + name.length);
    const plus = rest ? dutchValue(rest) : 0;
    return times !== undefined && plus !== undefined ? times * size + plus : undefined;
  }
  const compound = word.match(/^(een|twee|drie|vier|vijf|zes|zeven|acht|negen)(?:en|ën)(twintig|dertig|veertig|vijftig|zestig|zeventig|tachtig|negentig)$/);
  return compound ? dutchDigits[compound[1]!]! + dutch[compound[2]!]! : undefined;
}

/** Turns number words into digits: "three hundred and sixty" becomes "360", "twelve point five" becomes "12.5". */
export function digitize(text: string): string {
  const tokens =
    text
      .toLowerCase()
      .replace(/(\d),(\d{3})/g, "$1$2")
      .replace(/-/g, " ")
      .replace(/[×✕*]/g, " × ")
      .replace(/[÷/]/g, " ÷ ")
      .replace(/%/g, " percent ")
      .replace(/\.{3}|…/g, " … ")
      .match(/\d+(?:\.\d+)?|\p{L}+|[^\s\p{L}\d]/gu) ?? [];
  const out: string[] = [];
  let i = 0;
  while (i < tokens.length) {
    let current = 0;
    let total = 0;
    let any = false;
    let j = i;
    for (; j < tokens.length; j++) {
      const token = tokens[j]!;
      const next = tokens[j + 1];
      const word = englishValue(token);
      if (/^\d+(\.\d+)?$/.test(token) && !any) {
        current = Number(token);
        any = true;
      } else if (token === "a" && !any && (next === "hundred" || next === "thousand")) {
        current = 1;
        any = true;
      } else if (word !== undefined && any && current === 0 && total > 0) {
        current = word;
      } else if (word !== undefined) {
        if (!any) current = word;
        else if (current % 10 === 0 && current % 100 !== 0 && word < 10) current += word;
        else if (current >= 100 && current % 100 === 0) current += word;
        // "nineteen eighty four", "twelve fifty"
        else if (word >= 10 && current >= 10 && current < 100) current = current * 100 + word;
        else break;
        any = true;
      } else if (token === "hundred" && any) {
        current *= 100;
      } else if (token === "thousand" && any) {
        total += current * 1000;
        current = 0;
      } else if (token === "million" && any) {
        total += current * 1e6;
        current = 0;
      } else if (token === "and" && any && englishValue(next) !== undefined && (current >= 100 || total > 0)) {
        continue;
      } else if (token === "and" && any && next === "a" && tokens[j + 2] === "half") {
        current += 0.5;
        j += 2;
      } else if (token === "point" && any && next !== undefined && (englishValue(next) !== undefined || /^\d+$/.test(next))) {
        let fraction = "";
        let k = j + 1;
        for (; k < tokens.length; k++) {
          const digit = englishValue(tokens[k]);
          if (digit !== undefined && digit < 10) fraction += digit;
          else if (/^\d$/.test(tokens[k]!)) fraction += tokens[k];
          else break;
        }
        if (!fraction) break;
        current = Number(`${current}.${fraction}`);
        j = k - 1;
      } else {
        const value = any ? undefined : dutchValue(token);
        if (value === undefined) break;
        current = value;
        any = true;
      }
    }
    if (any) {
      out.push(String(total + current));
      i = j;
    } else {
      out.push(tokens[i]!);
      i++;
    }
  }
  return out.join(" ");
}

const operators: readonly (readonly [RegExp, string])[] = [
  [/^(times|x|×|keer|maal|by)$/, "*"],
  [/^(÷|over)$/, "/"],
  [/^(plus|\+)$/, "+"],
  [/^(minus|min|−)$/, "-"],
];
const operatorOf = (word: string | undefined) => (word === undefined ? undefined : operators.find(([pattern]) => pattern.test(word))?.[1]);
const correction = /^(no|wait|sorry|nee|wacht|sorry|actually|eigenlijk)$/;
const filler = /^(um+|uh+|eh+|hmm+|mm+|er+|ehm|[,.?!:;])$/;
const isNumber = (token: string | undefined) => token !== undefined && /^\d+(\.\d+)?$/.test(token);

/**
 * The plain arithmetic in what was said so far, as an expression, or undefined when it is not
 * plain arithmetic. The last sum spoken wins. A correction cue ("no wait, times four") or a
 * pause before the same operator ("minus eight… minus eight hundred") replaces the last operand.
 */
export function localExpression(words: string): string | undefined {
  const tokens = digitize(words)
    .replace(/\b(divided by|gedeeld door|delen door)\b/g, "÷")
    .replace(/\bmultiplied by\b/g, "×")
    .split(/\s+/)
    .filter((token) => token && !filler.test(token));
  let last: { a: string; op: string; b: string } | undefined;
  for (let i = 0; i < tokens.length; i++) {
    const token = tokens[i]!;
    if (isNumber(token)) {
      const op = operatorOf(tokens[i + 1]);
      if (op && isNumber(tokens[i + 2])) {
        last = { a: token, op, b: tokens[i + 2]! };
        i += 2;
        // Chained: "ten plus five plus three".
        while (operatorOf(tokens[i + 1]) && isNumber(tokens[i + 2])) {
          last = { a: `${last.a} ${last.op} ${last.b}`, op: operatorOf(tokens[i + 1])!, b: tokens[i + 2]! };
          i += 2;
        }
        continue;
      }
      if ((tokens[i + 1] === "percent" || tokens[i + 1] === "procent") && (tokens[i + 2] === "of" || tokens[i + 2] === "van") && isNumber(tokens[i + 3])) {
        last = { a: `${token} / 100`, op: "*", b: tokens[i + 3]! };
        i += 3;
        continue;
      }
      if (tokens[i + 1] === "squared" || tokens[i + 1] === "kwadraat") {
        last = { a: token, op: "^", b: "2" };
        i += 1;
        continue;
      }
    }
    if (!last) continue;
    // A correction names a new operator and operand; a full "A op B" said after it is read next and wins.
    const cue = correction.test(token);
    const pause = token === "…" && operatorOf(tokens[i + 1]) === last.op;
    if (!cue && !pause) continue;
    const rest = tokens.slice(i + 1, i + 5);
    const at = rest.findIndex((word, n) => operatorOf(word) !== undefined && rest[n - 1] !== "not" && isNumber(rest[n + 1]));
    if (at < 0 || (at > 0 && isNumber(rest[at - 1]))) continue;
    // "divided by sixteen, wait, by eighteen" keeps dividing.
    const op = rest[at] === "by" && last.op === "/" ? "/" : operatorOf(rest[at])!;
    last = { a: last.a, op, b: rest[at + 1]! };
  }
  return last && `${last.a} ${last.op} ${last.b}`;
}

// The model path.

const SumsArgs = Type.Object({
  sums: Type.Array(
    Type.Object({
      id: Type.String({ description: "s1, s2, ...; keep the id of a sum that is corrected." }),
      expr: Type.String({ description: "A mathjs expression. Never the answer." }),
      label: Type.String({ description: "What the sum is, in 1 to 4 words." }),
    }),
    { maxItems: 12 },
  ),
});
const checkSumsArgs = Compile(SumsArgs);

const showSumsTool: Tool = { name: "show_sums", description: "Shows the complete list of sums that should be visible now.", parameters: SumsArgs };

/** What the sums model is told; measured on spoken maths in the voice sums evaluation. */
export const sumsSystemPrompt = `You keep the "sums" shown above a learner's live speech transcript.
The learner is thinking out loud. The transcript comes from speech recognition: it may contain fillers, stutters, self corrections, recognition errors, and it may stop mid sentence.

Call show_sums with the COMPLETE list of sums that should be visible right now.
- A sum is one calculation the learner is actually doing or asking for. Write it as a mathjs expression. Never compute the answer yourself.
- Numbers may be words ("twenty seven", "fifteen hundred", "two fifty" = 250, "nineteen eighty four" = 1984 as a year). Write them as digits.
- Self corrections replace what they correct: "27 times 3, no wait, times 4" means 27 * 4 only. Keep the same id and change expr.
- Show a sum as soon as its operands are spoken. The learner does not need to say "equals" or the answer.
- If the transcript stops in the middle of a number or operand ("four hundred and", "divided by"), leave that sum out until it is complete.
- Units: use mathjs units when spoken (m, km, km/h, h, min, s, ms, g, kg, N, B, b, Mb/s). A plain count has no unit. Money: a plain number, with € or $ in front when the currency is said.
- "percent of": 15% of 80 is "15 / 100 * 80". "Three fifths of 120" is "3/5 * 120".
- A later sum may reference an earlier one by its id ("half of that" -> "s1 / 2").
- Keep ids stable across calls for the same sum. Drop a sum when the learner abandons it.
- Talk without a calculation (musing, reading, chapter numbers, dates on their own) gets no sums: call show_sums with an empty list.
- label: 1 to 4 words saying what the sum is.`;

export function sumsPrompt(words: string, visible: readonly HeardSum[], written: ReadonlyMap<string, string>): string {
  const lines = visible.map((sum) => `${sum.id}: ${sum.label ?? ""} = ${written.get(sum.id) ?? sum.expression}`).join("\n") || "(none)";
  return `Transcript (most recent speech, may end mid sentence):\n"${words}"\n\nSums currently visible:\n${lines}`;
}

/** The sums a model reply asks for: its show_sums call, or a JSON object in its text from a model that answered in words. */
export function writtenSums(reply: AssistantMessage): WrittenSum[] | undefined {
  const call = reply.content.find((part): part is ToolCall => part.type === "toolCall" && part.name === "show_sums");
  let args: unknown = call?.arguments;
  if (!call) {
    const text = reply.content.map((part) => (part.type === "text" ? part.text : "")).join("");
    try {
      args = JSON.parse(text.slice(text.indexOf("{"), text.lastIndexOf("}") + 1));
    } catch {
      return undefined;
    }
  }
  return checkSumsArgs.Check(args) ? args.sums : undefined;
}

export interface EagerSumsOptions {
  /** Models to ask, best first: a failing or slow one hands over to the next for the rest of this spoken turn. */
  readonly models: () => readonly TutorModel[];
  /** Called with what is heard and shown, every time it changes. */
  readonly onChange: (listening: Listening) => void;
  /** How long a model may take before the next one is tried, in milliseconds. */
  readonly timeout?: number;
}

/** One spoken turn's sums: one model call in flight, the newest words next, each reply replacing the sums. */
export interface EagerSums {
  readonly listening: Listening;
  hear(words: string): void;
  /** Ends the turn: the call in flight is cancelled and nothing changes any more. */
  stop(): void;
}

export function eagerSums({ models, onChange, timeout = 4000 }: EagerSumsOptions): EagerSums {
  let words = "";
  /** The last model reply, and the words it was for. */
  let fromModel: { readonly words: string; readonly sums: readonly HeardSum[] } = { words: "", sums: [] };
  let shown: readonly HeardSum[] = [];
  /** Expressions as written, by id, so the model sees what it wrote rather than the readable form. */
  const written = new Map<string, string>();
  let asking: AbortController | undefined;
  let preferred = 0;
  let stopped = false;
  /** Whether anything was heard yet, so the first words show even when empty. */
  let started = false;

  const show = () => {
    shown = fromModel.words === words ? fromModel.sums : withLocal(fromModel.sums, words, written);
    onChange({ words, sums: shown });
  };

  async function ask(): Promise<void> {
    while (!stopped && words.trim() && words !== fromModel.words) {
      const asked = words;
      const candidates = models();
      let reply: WrittenSum[] | undefined;
      for (let i = preferred; i < candidates.length && !stopped && reply === undefined; i++) {
        asking = new AbortController();
        reply = await call(candidates[i]!, sumsPrompt(asked, shown, written), asking, timeout);
        if (reply === undefined && !stopped) preferred = Math.min(i + 1, candidates.length - 1);
      }
      asking = undefined;
      if (stopped) return;
      if (reply === undefined) {
        // Every model failed: the local sums stay, and the next words try again.
        fromModel = { words: asked, sums: fromModel.sums };
        continue;
      }
      for (const sum of reply) written.set(sum.id, sum.expr);
      fromModel = { words: asked, sums: computeSums(reply) };
      show();
    }
  }

  return {
    get listening() {
      return { words, sums: shown };
    },
    hear(heard) {
      if (stopped || (heard === words && started)) return;
      started = true;
      words = heard;
      show();
      if (!asking) void ask();
    },
    stop() {
      stopped = true;
      asking?.abort();
    },
  };
}

/** Asks one model for the sums; undefined when it fails, answers without sums, or takes too long. */
async function call(model: TutorModel, prompt: string, controller: AbortController, timeout: number): Promise<WrittenSum[] | undefined> {
  const timer = setTimeout(() => controller.abort(), timeout);
  try {
    let reply: AssistantMessage | undefined;
    for await (const event of model({ systemPrompt: sumsSystemPrompt, messages: [{ role: "user", content: prompt, timestamp: Date.now() }], tools: [showSumsTool] }, controller.signal)) {
      if (event.type === "done") reply = event.message;
      if (event.type === "error") return undefined;
    }
    return reply && writtenSums(reply);
  } catch {
    return undefined;
  } finally {
    clearTimeout(timer);
  }
}

/**
 * The model's sums with the local sum for newer words: shown beside them, or in place of the
 * last one when it corrects it (same first number). Its id is one the model then keeps.
 */
function withLocal(sums: readonly HeardSum[], words: string, written: Map<string, string>): readonly HeardSum[] {
  const expr = localExpression(words);
  if (!expr) return sums;
  const id = (() => {
    const last = sums.at(-1);
    const first = (text: string | undefined) => text?.match(/^\(?\s*(\d+(?:\.\d+)?)/)?.[1];
    if (last && first(written.get(last.id) ?? last.expression) === first(expr)) return last.id;
    let n = sums.length + 1;
    while (sums.some((sum) => sum.id === `s${n}`)) n++;
    return `s${n}`;
  })();
  const [local] = computeSums([{ id, expr }]);
  if (!local || sums.some((sum) => sum.value === local.value)) return sums;
  written.set(id, expr);
  const kept = sums.filter((sum) => sum.id !== id);
  const label = sums.find((sum) => sum.id === id)?.label;
  return [...kept, label ? { ...local, label } : local];
}
