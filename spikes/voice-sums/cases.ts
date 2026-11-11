// Throwaway spike. Spoken utterances while a learner works a problem out loud.
// say: what the learner says, written the way it is spoken (number words, fillers).
// expect: values that must be visible on the pad at the end.
// forbid: values that must NOT be visible at the end (superseded by a self correction).
// none: the pad must be empty at the end.
// numbers: the numbers spoken, each with the spellings a transcript may use (for number accuracy).
// alsoOk: legitimate intermediate values (steps of a chain); not counted as spurious when shown during eager updates.
export type Case = { id: string; lang: "en" | "nl"; say: string; expect: string[]; forbid?: string[]; none?: boolean; alsoOk?: string[]; numbers?: string[][] };

export const cases: Case[] = [
  { id: "simple-times", lang: "en", say: "so twenty seven times three is", expect: ["81"] },
  { id: "correct-operand", lang: "en", say: "okay twenty seven times three, no wait, twenty seven times four", expect: ["108"], forbid: ["81"] },
  { id: "correct-short", lang: "en", say: "a hundred and forty four divided by sixteen, hmm, wait, by eighteen", expect: ["8"], forbid: ["9"] },
  { id: "correct-operator", lang: "en", say: "six times seven, wait no, not times, six plus seven", expect: ["13"], forbid: ["42"] },
  { id: "correct-first-number", lang: "en", say: "eighteen, no, eighty divided by five", expect: ["16"], forbid: ["3.6"] },
  { id: "correct-rate", lang: "en", say: "forty five minutes at eight euros an hour, no sorry, at twelve euros an hour", expect: ["9"], forbid: ["6"] },
  { id: "area-units", lang: "en", say: "um the area is like, twelve point five by eight metres", expect: ["100 m^2"] },
  { id: "fraction-of", lang: "en", say: "if I have three fifths of a hundred and twenty", expect: ["72"], alsoOk: ["0.6"] },
  { id: "percent-of", lang: "en", say: "fifteen percent of eighty", expect: ["12"] },
  { id: "distance", lang: "en", say: "a car goes ninety kilometres per hour for two and a half hours so the distance is", expect: ["225 km"] },
  { id: "stutter-divide", lang: "en", say: "uh so I need to divide, what, three hundred and sixty by, by twelve", expect: ["30"] },
  { id: "chain", lang: "en", say: "half of forty eight, and then plus seven", expect: ["31"], alsoOk: ["24"] },
  { id: "weight", lang: "en", say: "the mass is two kilos and gravity is nine point eight one so the weight is", expect: ["19.62 N"], alsoOk: ["2 kg", "9.81"] },
  { id: "pythagoras", lang: "en", say: "seven squared plus twenty four squared, and then the square root of that", expect: ["25"], alsoOk: ["49", "576", "625"] },
  { id: "recipe", lang: "en", say: "the recipe needs two hundred and fifty grams for four people but I'm cooking for six", expect: ["375 g"], alsoOk: ["62.5 g"] },
  { id: "sci-notation", lang: "en", say: "three point two times ten to the fifth, divided by four", expect: ["80000"], alsoOk: ["320000"] },
  { id: "big-minus", lang: "en", say: "one thousand two hundred minus, um, eight hundred and seventy five", expect: ["325"] },
  { id: "fractions-add", lang: "en", say: "two thirds plus one quarter", expect: ["0.9167"] },
  { id: "speed", lang: "en", say: "speed is distance over time, so a hundred metres in nine point five eight seconds", expect: ["10.44 m/s"], alsoOk: ["100 m"] },
  { id: "years", lang: "en", say: "she was born in nineteen eighty four and now it's twenty twenty six so she's", expect: ["42"], alsoOk: ["1984", "2026"] },
  { id: "millions", lang: "en", say: "two point five million divided by fifty thousand", expect: ["50"] },
  { id: "self-restart", lang: "en", say: "that's like thirty two, thirty two what, thirty two percent of two fifty", expect: ["80"], alsoOk: ["0.32"] },
  { id: "refer-back", lang: "en", say: "the rectangle is twelve by five, so that's sixty, and the triangle is half of that", expect: ["60", "30"], alsoOk: ["60"] },
  { id: "musing", lang: "en", say: "I don't really get why we flip the fraction when we divide", expect: [], none: true },
  { id: "musing-numbers", lang: "en", say: "okay so chapter three is about the first two laws, let me reread that part", expect: [], none: true },
  { id: "queue-delay", lang: "en", say: "fifteen hundred packets of fifteen hundred bytes at a hundred megabit per second, how long is that", expect: ["180 ms"], alsoOk: ["2.25 MB", "2.25e6", "18 Mb"] },
  { id: "nl-times", lang: "nl", say: "dus zevenentwintig keer drie, nee wacht, keer vier", expect: ["108"], forbid: ["81"] },
  { id: "nl-percent", lang: "nl", say: "eh vijftien procent van tachtig euro", expect: ["12"] },
  { id: "nl-divide", lang: "nl", say: "driehonderdzestig gedeeld door twaalf", expect: ["30"] },
];

// Numbers spoken in the cases the owner recorded (RECORD.md). Each entry is one spoken number, with
// accepted spellings; a number said twice appears twice.
const N: Record<string, string[][]> = {
  "simple-times": [["27", "twenty seven", "twenty-seven"], ["3", "three"]],
  "correct-operand": [["27", "twenty seven", "twenty-seven"], ["3", "three"], ["27", "twenty seven", "twenty-seven"], ["4", "four"]],
  "area-units": [["12.5", "twelve point five"], ["8", "eight"]],
  "distance": [["90", "ninety"], ["2.5", "2 and a half", "two and a half", "2 1/2", "2½"]],
  "stutter-divide": [["360", "three hundred and sixty", "three hundred sixty"], ["12", "twelve"]],
  "big-minus": [["1200", "1,200", "one thousand two hundred", "twelve hundred"], ["875", "eight hundred and seventy five", "eight hundred and seventy-five", "eight hundred seventy five"]],
  "years": [["1984", "nineteen eighty four", "nineteen eighty-four"], ["2026", "twenty twenty six", "twenty twenty-six"]],
  "musing": [],
  "nl-times": [["27", "zevenentwintig"], ["3", "drie"], ["4", "vier"]],
  "nl-percent": [["15", "vijftien"], ["80", "tachtig"]],
};
for (const c of cases) if (N[c.id]) c.numbers = N[c.id];
