import type { Tool } from "@earendil-works/pi-ai";
import type { HeardSum, Listening } from "@flawlezz/protocol";
import { all, create } from "mathjs";
import Type from "typebox";
import { Compile } from "typebox/compile";
import { eager, toolArguments } from "./eager.ts";
import type { TutorModel } from "./model.ts";

/**
 * Sums worked out while the learner talks. A model only turns the words into mathjs
 * expressions; mathjs computes, so a model never does arithmetic. Plain spoken arithmetic is
 * also read locally, which shows a sum before any model replies.
 */

// mathjs types its full bundle as possibly missing (TypeScript agrees); the package always ships it.
// biome-ignore lint/suspicious/noUnnecessaryConditions: Biome reads `all` as always defined, TypeScript as possibly undefined.
if (all === undefined) {
	throw new Error("mathjs ships without its function bundle");
}
const math = create(all);

// Model output is evaluated, so nothing in an expression may change the calculator itself.
const refuse = () => {
	throw new Error("not available in sums");
};
const limited = Object.fromEntries(
	[
		"import",
		"createUnit",
		"evaluate",
		"parse",
		"compile",
		"simplify",
		"derivative",
		"resolve",
		"reviver",
		"chain",
	].map((name) => [name, refuse]),
);
const evaluateExpression = math.evaluate.bind(math);
const isUnit = (word: string) => {
	try {
		return math.Unit.isValuelessUnit(word);
	} catch {
		return false;
	}
};
math.import(limited, { override: true });

const sumId = /^[a-z]\w{0,15}$/i;
const currencySign = /[€$]/;
const unitPower = /\^\d$/;

function format(value: unknown): string {
	if (
		typeof value === "number" &&
		Number.isInteger(value) &&
		Math.abs(value) < 1e15
	) {
		return String(value);
	}
	return math.format(value as number, {
		precision: 6,
		lowerExp: -9,
		upperExp: 15,
	});
}

/**
 * Fixes found on spoken sums: "min" is mathjs's minimum function, not minutes; mathjs binds
 * "12 / 1 h" as (12 / 1) h and "x / 100 Mb/s" as (x / 100 Mb) / s, so every "number unit"
 * quantity is grouped to act as one value; currency signs are dropped.
 */
function prepare(expr: string): string {
	const plain = expr
		.replace(/[€$]/g, "")
		.replace(/×/g, "*")
		.replace(/÷/g, "/")
		.replace(/(\d)\s*mins?\b/g, "$1 minute");
	return plain.replace(
		/(\d+(?:\.\d+)?(?:e[+-]?\d+)?)\s*([A-Za-z]+(?:\^\d)?(?:\s*\/\s*[A-Za-z]+(?:\^\d)?)?)\b/g,
		(whole, number: string, unit: string) => {
			const bare = (part: string) => part.trim().replace(unitPower, "");
			if (unit.split("/").every((part) => isUnit(bare(part)))) {
				return `(${number} ${unit})`;
			}
			// Not all parts are units, so `unit` has a slash: group the quantity before it.
			const slash = unit.indexOf("/");
			const quantity = unit.slice(0, slash);
			if (slash > 0 && isUnit(bare(quantity))) {
				return `(${number} ${quantity.trim()})${unit.slice(slash)}`;
			}
			return whole;
		},
	);
}

/** The expression as the learner reads it: "27 × 3", with earlier sums by their value. */
function readable(expr: string, shown: ReadonlyMap<string, string>): string {
	return expr
		.replace(/\b[a-z]\w*\b/gi, (word) => shown.get(word) ?? word)
		.replace(/\s+to\s+/g, " in ")
		.replace(/\s*\*\s*/g, " × ")
		.replace(/\s*\/\s*(?=\d|\()/g, " ÷ ")
		.replace(
			/(?<=[\d)]|\s)\s*([+-])\s*(?=[\d(€$])/g,
			(_, sign: string) => ` ${sign === "-" ? "−" : "+"} `,
		)
		.replace(/\s+/g, " ")
		.trim();
}

// The local reader: plain arithmetic in English or Dutch, such as "twenty seven times three",
// "fifteen percent of eighty" or "nee wacht, keer vier". Anything else is left to the model.

const english: Readonly<Record<string, number>> = {
	zero: 0,
	one: 1,
	two: 2,
	three: 3,
	four: 4,
	five: 5,
	six: 6,
	seven: 7,
	eight: 8,
	nine: 9,
	ten: 10,
	eleven: 11,
	twelve: 12,
	thirteen: 13,
	fourteen: 14,
	fifteen: 15,
	sixteen: 16,
	seventeen: 17,
	eighteen: 18,
	nineteen: 19,
	twenty: 20,
	thirty: 30,
	forty: 40,
	fifty: 50,
	sixty: 60,
	seventy: 70,
	eighty: 80,
	ninety: 90,
};
const dutchDigits: Readonly<Record<string, number>> = {
	een: 1,
	twee: 2,
	drie: 3,
	vier: 4,
	vijf: 5,
	zes: 6,
	zeven: 7,
	acht: 8,
	negen: 9,
};
const dutch: Readonly<Record<string, number>> = {
	...dutchDigits,
	nul: 0,
	tien: 10,
	elf: 11,
	twaalf: 12,
	dertien: 13,
	veertien: 14,
	vijftien: 15,
	zestien: 16,
	zeventien: 17,
	achttien: 18,
	negentien: 19,
	twintig: 20,
	dertig: 30,
	veertig: 40,
	vijftig: 50,
	zestig: 60,
	zeventig: 70,
	tachtig: 80,
	negentig: 90,
};
/** The value of `word` in a table of number words; undefined when the table lacks it. */
const valueIn =
	(table: Readonly<Record<string, number>>) => (word: string | undefined) =>
		word !== undefined && Object.hasOwn(table, word) ? table[word] : undefined;
const englishValue = valueIn(english);
const dutchDigitValue = valueIn(dutchDigits);
const dutchWordValue = valueIn(dutch);
const dutchCompound =
	/^(een|twee|drie|vier|vijf|zes|zeven|acht|negen)(?:en|ën)(twintig|dertig|veertig|vijftig|zestig|zeventig|tachtig|negentig)$/;

/** Dutch writes numbers as one word: "zevenentwintig", "driehonderdzestig", "duizendtweehonderd". */
function dutchValue(word: string): number | undefined {
	const whole = dutchWordValue(word);
	if (whole !== undefined) {
		return whole;
	}
	for (const [name, size] of [
		["duizend", 1000],
		["honderd", 100],
	] as const) {
		const at = word.indexOf(name);
		if (at < 0) {
			continue;
		}
		const times = at > 0 ? dutchValue(word.slice(0, at)) : 1;
		const rest = word.slice(at + name.length);
		const plus = rest ? dutchValue(rest) : 0;
		return times !== undefined && plus !== undefined
			? times * size + plus
			: undefined;
	}
	const [, onesWord, tensWord] = word.match(dutchCompound) ?? [];
	const ones = dutchDigitValue(onesWord);
	const tens = dutchWordValue(tensWord);
	return ones !== undefined && tens !== undefined ? ones + tens : undefined;
}

/** A number being read from words: "three hundred and sixty" is `current` 360 once read, and `total` collects thousands and millions before it. */
interface NumberRun {
	current: number;
	total: number;
	any: boolean;
}

/**
 * One way of taking the next token into a number. Returns the index after what it took, or
 * undefined when the token is not for it.
 */
type NumberStep = (
	tokens: readonly string[],
	at: number,
	run: NumberRun,
) => number | undefined;

const digits = /^\d+(\.\d+)?$/;
const singleDigit = /^\d$/;
const wholeDigits = /^\d+$/;
const isDigits = (token: string) => digits.test(token);

/** The first token of a number: digits, or "a hundred" and "a thousand". */
const startNumber: NumberStep = (tokens, at, run) => {
	const token = tokens[at];
	if (run.any || token === undefined) {
		return;
	}
	if (isDigits(token)) {
		run.current = Number(token);
	} else if (
		token === "a" &&
		(tokens[at + 1] === "hundred" || tokens[at + 1] === "thousand")
	) {
		run.current = 1;
	} else {
		return;
	}
	run.any = true;
	return at + 1;
};

/** Adds a number word to the digits so far when they can go together: "twenty one", "nineteen eighty four". */
function joinWord(run: NumberRun, word: number): boolean {
	if (!run.any) {
		run.current = word;
	} else if (run.current % 10 === 0 && run.current % 100 !== 0 && word < 10) {
		run.current += word;
	} else if (run.current >= 100 && run.current % 100 === 0) {
		run.current += word;
	}
	// "nineteen eighty four", "twelve fifty"
	else if (word >= 10 && run.current >= 10 && run.current < 100) {
		run.current = run.current * 100 + word;
	} else {
		return false;
	}
	run.any = true;
	return true;
}

const englishWord: NumberStep = (tokens, at, run) => {
	const word = englishValue(tokens[at]);
	if (word === undefined) {
		return;
	}
	if (run.any && run.current === 0 && run.total > 0) {
		run.current = word;
		return at + 1;
	}
	return joinWord(run, word) ? at + 1 : undefined;
};

const scaleWord: NumberStep = (tokens, at, run) => {
	const token = tokens[at];
	if (!run.any) {
		return;
	}
	if (token === "hundred") {
		run.current *= 100;
	} else if (token === "thousand" || token === "million") {
		run.total += run.current * (token === "thousand" ? 1000 : 1e6);
		run.current = 0;
	} else {
		return;
	}
	return at + 1;
};

/** "and" inside a number: skipped in "three hundred and sixty", and "and a half" adds one half. */
const andWord: NumberStep = (tokens, at, run) => {
	const next = tokens[at + 1];
	if (tokens[at] !== "and" || !run.any) {
		return;
	}
	if (
		englishValue(next) !== undefined &&
		(run.current >= 100 || run.total > 0)
	) {
		return at + 1;
	}
	if (next !== "a" || tokens[at + 2] !== "half") {
		return;
	}
	run.current += 0.5;
	return at + 3;
};

/** "twelve point five": the digits after "point", up to the first token that is not one. */
const decimalPoint: NumberStep = (tokens, at, run) => {
	const next = tokens[at + 1];
	if (
		tokens[at] !== "point" ||
		!run.any ||
		next === undefined ||
		(englishValue(next) === undefined && !wholeDigits.test(next))
	) {
		return;
	}
	let fraction = "";
	let end = at + 1;
	for (; end < tokens.length; end++) {
		const token = tokens[end];
		const digit = englishValue(token);
		if (digit !== undefined && digit < 10) {
			fraction += digit;
		} else if (token !== undefined && singleDigit.test(token)) {
			fraction += token;
		} else {
			break;
		}
	}
	if (!fraction) {
		return;
	}
	run.current = Number(`${run.current}.${fraction}`);
	return end;
};

/** The first word of a number, in Dutch: "zevenentwintig". */
const dutchWord: NumberStep = (tokens, at, run) => {
	const token = tokens[at];
	const value = run.any || token === undefined ? undefined : dutchValue(token);
	if (value === undefined) {
		return;
	}
	run.current = value;
	run.any = true;
	return at + 1;
};

const numberSteps: readonly NumberStep[] = [
	startNumber,
	englishWord,
	scaleWord,
	andWord,
	decimalPoint,
	dutchWord,
];

/** The number written from `start` on, as digits, and the index after it; undefined when no number starts there. */
function readNumber(
	tokens: readonly string[],
	start: number,
): { readonly digits: string; readonly end: number } | undefined {
	const run: NumberRun = { current: 0, total: 0, any: false };
	let at = start;
	while (at < tokens.length) {
		let next: number | undefined;
		for (const step of numberSteps) {
			next = step(tokens, at, run);
			if (next !== undefined) {
				break;
			}
		}
		if (next === undefined) {
			break;
		}
		at = next;
	}
	return run.any
		? { digits: String(run.total + run.current), end: at }
		: undefined;
}

const operators: readonly (readonly [RegExp, string])[] = [
	[/^(times|x|×|keer|maal|by)$/, "*"],
	[/^(÷|over)$/, "/"],
	[/^(plus|\+)$/, "+"],
	[/^(minus|min|−)$/, "-"],
];
const operatorOf = (word: string | undefined) =>
	word === undefined
		? undefined
		: operators.find(([pattern]) => pattern.test(word))?.[1];
const correction = /^(no|wait|sorry|nee|wacht|sorry|actually|eigenlijk)$/;
const filler = /^(um+|uh+|eh+|hmm+|mm+|er+|ehm|[,.?!:;])$/;
const isNumber = (token: string | undefined): token is string =>
	token !== undefined && digits.test(token);

interface Sum {
	readonly a: string;
	readonly op: string;
	readonly b: string;
}

/** The sum that starts at the number at `at`, and the index of its last token: "A op B", chained, "N percent of M", "N squared". */
function sumAt(
	tokens: readonly string[],
	at: number,
): { readonly sum: Sum; readonly end: number } | undefined {
	const token = tokens[at];
	if (!isNumber(token)) {
		return undefined;
	}
	const op = operatorOf(tokens[at + 1]);
	const b = tokens[at + 2];
	if (op && isNumber(b)) {
		let sum: Sum = { a: token, op, b };
		let end = at + 2;
		// Chained: "ten plus five plus three".
		let nextOp = operatorOf(tokens[end + 1]);
		let nextB = tokens[end + 2];
		while (nextOp && isNumber(nextB)) {
			sum = { a: `${sum.a} ${sum.op} ${sum.b}`, op: nextOp, b: nextB };
			end += 2;
			nextOp = operatorOf(tokens[end + 1]);
			nextB = tokens[end + 2];
		}
		return { sum, end };
	}
	const whole = tokens[at + 3];
	if (
		(tokens[at + 1] === "percent" || tokens[at + 1] === "procent") &&
		(tokens[at + 2] === "of" || tokens[at + 2] === "van") &&
		isNumber(whole)
	) {
		return { sum: { a: `${token} / 100`, op: "*", b: whole }, end: at + 3 };
	}
	if (tokens[at + 1] === "squared" || tokens[at + 1] === "kwadraat") {
		return { sum: { a: token, op: "^", b: "2" }, end: at + 1 };
	}
	return undefined;
}

/** `last` as a cue at `at` corrects it: the new operator and operand replace the old ones. Undefined when there is no correction. */
function corrected(
	tokens: readonly string[],
	at: number,
	last: Sum,
): Sum | undefined {
	// A correction names a new operator and operand; a full "A op B" said after it is read next and wins.
	const token = tokens[at];
	if (token === undefined) {
		return undefined;
	}
	const cue = correction.test(token);
	const pause = token === "…" && operatorOf(tokens[at + 1]) === last.op;
	if (!(cue || pause)) {
		return undefined;
	}
	const rest = tokens.slice(at + 1, at + 5);
	for (const [n, word] of rest.entries()) {
		const op = operatorOf(word);
		const b = rest[n + 1];
		if (op === undefined || rest[n - 1] === "not" || !isNumber(b)) {
			continue;
		}
		if (n > 0 && isNumber(rest[n - 1])) {
			return undefined;
		}
		// "divided by sixteen, wait, by eighteen" keeps dividing.
		return { a: last.a, op: word === "by" && last.op === "/" ? "/" : op, b };
	}
	return undefined;
}

const divisionWords = /\b(divided by|gedeeld door|delen door)\b/g;
const multiplicationWords = /\bmultiplied by\b/g;
const whitespace = /\s+/;
const leadingNumber = /^\(?\s*(\d+(?:\.\d+)?)/;

// The model path.

const SumsArgs = Type.Object({
	sums: Type.Array(
		Type.Object({
			id: Type.String({
				description: "s1, s2, ...; keep the id of a sum that is corrected.",
			}),
			expr: Type.String({
				description: "A mathjs expression. Never the answer.",
			}),
			label: Type.String({ description: "What the sum is, in 1 to 4 words." }),
		}),
		{ maxItems: 12 },
	),
});
const checkSumsArgs = Compile(SumsArgs);

const showSumsTool: Tool = {
	name: "show_sums",
	description: "Shows the complete list of sums that should be visible now.",
	parameters: SumsArgs,
};

/** Asks one model for the sums; undefined when it fails or answers without sums. */
async function call(
	model: TutorModel,
	prompt: string,
	signal: AbortSignal,
): Promise<WrittenSum[] | undefined> {
	const args = await toolArguments(
		model,
		sumsSystemPrompt,
		prompt,
		showSumsTool,
		signal,
	);
	return checkSumsArgs.Check(args) ? args.sums : undefined;
}

/**
 * The model's sums with the local sum for newer words: shown beside them, or in place of the
 * last one when it corrects it (same first number). Its id is one the model then keeps.
 */
function withLocal(
	sums: readonly HeardSum[],
	words: string,
	written: Map<string, string>,
): readonly HeardSum[] {
	const expr = localExpression(words);
	if (!expr) {
		return sums;
	}
	const id = (() => {
		const last = sums.at(-1);
		const first = (text: string | undefined) => text?.match(leadingNumber)?.[1];
		if (
			last &&
			first(written.get(last.id) ?? last.expression) === first(expr)
		) {
			return last.id;
		}
		let n = sums.length + 1;
		while (sums.some((sum) => sum.id === `s${n}`)) {
			n++;
		}
		return `s${n}`;
	})();
	const [local] = computeSums([{ id, expr }]);
	if (!local || sums.some((sum) => sum.value === local.value)) {
		return sums;
	}
	written.set(id, expr);
	const kept = sums.filter((sum) => sum.id !== id);
	const label = sums.find((sum) => sum.id === id)?.label;
	return [...kept, label ? { ...local, label } : local];
}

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
		if (!sumId.test(id) || shown.has(id) || expr.length > 200) {
			continue;
		}
		try {
			const money = expr.match(currencySign)?.[0];
			const value: unknown = evaluateExpression(prepare(expr), scope);
			if (
				!(
					(typeof value === "number" && Number.isFinite(value)) ||
					math.isUnit(value)
				)
			) {
				continue;
			}
			scope.set(id, value);
			const text =
				money && typeof value === "number"
					? `${money} ${value.toFixed(2)}`
					: format(value);
			shown.set(id, text);
			sums.push({
				id,
				expression: readable(expr, shown),
				value: text,
				...(label?.trim() ? { label: label.trim() } : {}),
			});
		} catch {
			// A sum that does not compute (half spoken, misheard) is not shown.
		}
	}
	return sums;
}

/**
 * Turns number words into digits: "three hundred and sixty" becomes "360", "twelve point five"
 * becomes "12.5". Other words keep their case and a unit keeps its slash, because case and slash
 * are the unit: "Mb/s" is megabits per second, "mb ÷ s" would be millibits divided by seconds.
 */
export function digitize(text: string): string {
	const tokens =
		text
			.replace(/(\d),(\d{3})/g, "$1$2")
			.replace(/-/g, " ")
			.replace(/[×✕*]/g, " × ")
			.replace(/÷|(?<!\p{L})\/|\/(?!\p{L})/gu, " ÷ ")
			.replace(/%/g, " percent ")
			.replace(/\.{3}|…/g, " … ")
			.match(/\d+(?:\.\d+)?|\p{L}+(?:\/\p{L}+)*|[^\s\p{L}\d]/gu) ?? [];
	const words = tokens.map((token) => token.toLowerCase());
	const out: string[] = [];
	let i = 0;
	while (i < tokens.length) {
		const number = readNumber(words, i);
		out.push(number ? number.digits : (tokens[i] ?? ""));
		i = number ? number.end : i + 1;
	}
	return out.join(" ");
}

/**
 * The plain arithmetic in what was said so far, as an expression, or undefined when it is not
 * plain arithmetic. The last sum spoken wins. A correction cue ("no wait, times four") or a
 * pause before the same operator ("minus eight… minus eight hundred") replaces the last operand.
 */
export function localExpression(words: string): string | undefined {
	const tokens = digitize(words.toLowerCase())
		.replace(divisionWords, "÷")
		.replace(multiplicationWords, "×")
		.split(whitespace)
		.filter((token) => token && !filler.test(token));
	let last: Sum | undefined;
	for (let i = 0; i < tokens.length; i++) {
		const found = sumAt(tokens, i);
		if (found) {
			last = found.sum;
			i = found.end;
		} else if (last) {
			last = corrected(tokens, i, last) ?? last;
		}
	}
	return last && `${last.a} ${last.op} ${last.b}`;
}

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
- When the learner wants a result in a unit ("in megabits per second", "how many kB/s is that", "in milliseconds"), convert it with mathjs "to": "s2 to Mb/s", "64 kB / 200 ms to kB/s". Use the unit they ask for; a conversion of an earlier sum is its own sum.
- Keep ids stable across calls for the same sum. Drop a sum when the learner abandons it.
- Talk without a calculation (musing, reading, chapter numbers, dates on their own) gets no sums: call show_sums with an empty list.
- label: 1 to 4 words saying what the sum is.`;

export function sumsPrompt(
	words: string,
	visible: readonly HeardSum[],
	written: ReadonlyMap<string, string>,
): string {
	const lines =
		visible
			.map(
				(sum) =>
					`${sum.id}: ${sum.label ?? ""} = ${written.get(sum.id) ?? sum.expression}`,
			)
			.join("\n") || "(none)";
	return `Transcript (most recent speech, may end mid sentence):\n"${words}"\n\nSums currently visible:\n${lines}`;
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
	readonly hear: (words: string) => void;
	/** Resolves once the sums are up to date with the newest words, or every model failed on them. */
	readonly settled: () => Promise<void>;
	/** Ends the turn: the call in flight is cancelled and nothing changes any more. */
	readonly stop: () => void;
}

export function eagerSums({
	models,
	onChange,
	timeout,
}: EagerSumsOptions): EagerSums {
	let words = "";
	/** The last model reply, and the words it was for. */
	let fromModel: {
		readonly words: string;
		readonly sums: readonly HeardSum[];
	} = { words: "", sums: [] };
	let shown: readonly HeardSum[] = [];
	/** Expressions as written, by id, so the model sees what it wrote rather than the readable form. */
	const written = new Map<string, string>();
	/** Whether anything was heard yet, so the first words show even when empty. */
	let started = false;
	let stopped = false;

	const show = () => {
		shown =
			fromModel.words === words
				? fromModel.sums
				: withLocal(fromModel.sums, words, written);
		onChange({ words, sums: shown });
	};
	const asking = eager<WrittenSum[]>({
		models,
		timeout,
		ask: (model, asked, signal) =>
			call(model, sumsPrompt(asked, shown, written), signal),
		onReply(asked, reply) {
			// Every model failed: the local sums stay, and the next words try again.
			if (reply === undefined) {
				fromModel = { words: asked, sums: fromModel.sums };
				return;
			}
			for (const sum of reply) {
				written.set(sum.id, sum.expr);
			}
			fromModel = { words: asked, sums: computeSums(reply) };
			show();
		},
	});

	return {
		get listening() {
			return { words, sums: shown };
		},
		hear(heard) {
			if (stopped || (heard === words && started)) {
				return;
			}
			started = true;
			words = heard;
			show();
			asking.hear(heard);
		},
		settled: () => asking.settled(),
		stop() {
			stopped = true;
			asking.stop();
		},
	};
}
