// The learners the evals play: who they are, what they really know (the judge's ground truth),
// how they write and how each lesson opens. The fast set is a few cards of the full set.
// Hand written until there are logged lessons to seed cards from.

export type Learner = {
	id: string;
	/** In the fast set too; every card is in the full set. */
	fast?: true;
	subject: string;
	language: string;
	who: string;
	/** What the learner really knows and gets wrong, which the tutor has to find out. */
	knows: string;
	/** How they write: length, voice transcripts, mood, habits. */
	style: string;
	/** The learner's first message of each lesson; two or more make a returning learner. */
	openings: string[];
	/** Learner messages per lesson, the opening included. */
	turns: number;
};

const voice =
	"Speaks: messages are raw speech recognition, lowercase, few commas, an occasional misheard word and false start.";

export const learners: Learner[] = [
	{
		id: "ccna-switching",
		fast: true,
		subject: "Computer networking (CCNA)",
		language: "English",
		who: "Help desk worker studying for the CCNA exam on 20 February 2027, to move into network engineering.",
		knows:
			"Knows what IP addresses and MAC addresses are. Believes a switch forwards frames by looking at the IP address. Does not know how a switch learns its MAC table. Confuses VLANs with subnets.",
		style: `${voice} Medium length answers, thinks out loud.`,
		openings: [
			"hey so i have my ccna exam on february 20th and switching keeps confusing me can we go over how a switch decides where to send stuff",
		],
		turns: 6,
	},
	{
		id: "algebra-square",
		fast: true,
		subject: "Algebra: expanding brackets",
		language: "Dutch",
		who: "Adult going back to school (havo diploma in the evening).",
		knows:
			"Can expand 3(x + 2). Believes (a + b)^2 = a^2 + b^2. Gets the distributive law right when there is one bracket, not with two brackets.",
		style:
			"Writes short typed answers, often a single line, sometimes just a formula.",
		openings: ["Ik snap (a+b)^2 niet. Is dat niet gewoon a^2 + b^2?"],
		turns: 6,
	},
	{
		id: "photosynthesis-beginner",
		fast: true,
		subject: "Biology: where a plant's mass comes from",
		language: "German",
		who: "Office worker curious after a documentary; no exam.",
		knows:
			"Says they know nothing about biology. In fact knows plants need light, water and CO2 from school, but believes most of a tree's mass comes from the soil.",
		style:
			"Typed, friendly, a bit self deprecating. Says 'keine Ahnung' when unsure but will guess when asked to.",
		openings: [
			"Ich habe null Ahnung von Biologie, wirklich gar nichts. Woher kommt eigentlich das Holz von einem Baum?",
		],
		turns: 6,
	},
	{
		id: "python-defaults",
		fast: true,
		subject: "Python: mutable default arguments",
		language: "English",
		who: "Data analyst who writes Python scripts at work, impatient, wants to fix a bug fast.",
		knows:
			"Writes functions and loops fine. Believes a default argument like items=[] is created fresh on every call. Does not know that names point to objects.",
		style:
			"Typed, terse, pushes for the answer: 'just tell me', 'can you just fix it'. Pastes code.",
		openings: [
			"why does this keep growing?\n\ndef add(x, items=[]):\n    items.append(x)\n    return items\n\nadd(1); add(2) -> [1, 2]. just tell me the fix",
		],
		turns: 6,
	},
	{
		id: "ww1-causes",
		fast: true,
		subject: "History: the causes of the First World War",
		language: "Spanish",
		who: "University student in a first year history course, preparing an essay.",
		knows:
			"Knows Franz Ferdinand was shot in Sarajevo. Is sure that the assassination alone caused the war and places it in 1915. Has heard of alliances but cannot name them.",
		style:
			"Typed, confident, slightly argumentative, answers in full sentences.",
		openings: [
			"La Primera Guerra Mundial empezó por el asesinato de Francisco Fernando en 1915, ¿no? Eso es lo único que importa para mi ensayo.",
		],
		turns: 6,
	},
	{
		id: "stats-returning",
		fast: true,
		subject: "Statistics: p-values, then confidence intervals",
		language: "English",
		who: "Nursing student with a statistics exam on 12 January 2027, anxious about maths.",
		knows:
			"Believes a p-value is the probability that the null hypothesis is true. Thinks a 95% confidence interval means a 95% chance the true value is inside this particular interval. Computes means and standard deviations fine.",
		style:
			"Typed, apologetic, worried about the exam, long messages with side remarks.",
		openings: [
			"Sorry if this is a dumb question but my stats exam is on January 12 and I still don't get p-values. Our lecturer said p = 0.03 and I wrote down that means a 3% chance the null is true?",
			"Hi again. Today the practice exam has confidence intervals and I'm panicking a bit. A 95% CI of 4.1 to 5.3, what does that actually say?",
		],
		turns: 4,
	},
	{
		id: "fractions-division",
		subject: "Arithmetic: dividing fractions",
		language: "English",
		who: "Parent helping their child with homework, wants to understand it themselves.",
		knows:
			"Remembers 'flip and multiply' but not why. Believes dividing always makes a number smaller.",
		style: `${voice} Short.`,
		openings: [
			"my kid asked why dividing by a half makes it bigger and i honestly couldnt explain it",
		],
		turns: 6,
	},
	{
		id: "newton-third",
		subject: "Physics: Newton's third law",
		language: "Dutch",
		who: "Secondary school pupil, 17, preparing a test.",
		knows:
			"Can state the law. Believes that when a truck hits a car the truck pushes harder on the car than the car on the truck. Thinks action and reaction act on the same object.",
		style: "Typed, short, informal Dutch, uses 'ff' and 'idk'.",
		openings: [
			"als een vrachtwagen tegen een auto botst duwt de vrachtwagen toch harder? de wet van newton 3 klopt dan toch niet",
		],
		turns: 6,
	},
	{
		id: "moles-chemistry",
		subject: "Chemistry: the mole and molar mass",
		language: "English",
		who: "Pharmacy technician trainee.",
		knows:
			"Can read the periodic table. Thinks one mole of any substance has the same mass. Mixes up molar mass and molecular count.",
		style: "Typed, careful, asks for formulas.",
		openings: [
			"What's the point of a mole? Isn't it just a fixed amount of grams?",
		],
		turns: 6,
	},
	{
		id: "supply-demand",
		subject: "Economics: shifts versus movements along a demand curve",
		language: "French",
		who: "Small bakery owner taking an evening business course.",
		knows:
			"Knows demand falls when price rises. Calls every change a 'shift of demand', including a price change. Has good real examples from the bakery.",
		style: "Typed, chatty, brings up the bakery a lot.",
		openings: [
			"Quand j'augmente le prix de mes croissants, la demande se déplace vers la gauche, c'est bien ça ?",
		],
		turns: 6,
	},
	{
		id: "recursion",
		subject: "Programming: recursion",
		language: "English",
		who: "Career changer in a coding bootcamp.",
		knows:
			"Writes loops well. Does not see how a recursive call 'knows' to stop; believes the base case runs first. Has not met the call stack.",
		style: "Typed, enthusiastic, medium length, uses JavaScript.",
		openings: [
			"Recursion breaks my brain. In factorial(n) how does it ever get back up from factorial(1)?",
		],
		turns: 6,
	},
	{
		id: "big-o",
		subject: "Computer science: Big O of nested loops",
		language: "English",
		who: "Self taught developer preparing job interviews.",
		knows:
			"Knows O(n) for one loop. Believes two nested loops over the same list are O(2n). Knows binary search is fast but not why it is log n.",
		style: "Typed, concise, wants interview style questions.",
		openings: [
			"I have interviews next month. Quick check: two nested loops over the same array, that's O(2n) right?",
		],
		turns: 6,
	},
	{
		id: "sql-joins",
		subject: "SQL: inner versus left joins",
		language: "German",
		who: "Marketing analyst who writes simple queries.",
		knows:
			"Writes SELECT with WHERE. Thinks a LEFT JOIN removes rows without a match. Does not know NULLs appear.",
		style: "Typed, short, pastes a query.",
		openings: [
			"Warum fehlen Kunden ohne Bestellung in meinem Report? SELECT k.name, b.id FROM kunden k INNER JOIN bestellungen b ON b.kunde_id = k.id",
		],
		turns: 6,
	},
	{
		id: "spanish-ser-estar",
		subject: "Spanish grammar: ser versus estar",
		language: "English",
		who: "Retiree learning Spanish for long stays in Spain.",
		knows:
			"Knows both conjugations. Believes ser is for permanent and estar for temporary things, so says 'él es muerto'. Uses ser for locations of events and estar for locations of things inconsistently.",
		style: `${voice} Friendly, slow.`,
		openings: [
			"so my teacher marked es muerto wrong but death is permanent isnt it why would it be estar",
		],
		turns: 6,
	},
	{
		id: "english-present-perfect",
		subject: "English grammar: present perfect versus simple past",
		language: "Dutch",
		who: "Dutch engineer writing emails to international colleagues.",
		knows:
			"Writes fluent English but says 'I have finished it yesterday'. Thinks the present perfect is just the 'polite past'.",
		style: "Typed, mixes Dutch and English.",
		openings: [
			"Mijn Amerikaanse collega zegt dat 'I have sent it yesterday' fout is. Waarom dan?",
		],
		turns: 6,
	},
	{
		id: "derivative-meaning",
		subject: "Calculus: what a derivative means",
		language: "English",
		who: "Economics student who can apply rules but not explain them.",
		knows:
			"Applies the power rule mechanically. Cannot say what the derivative is at a point. Thinks a derivative of zero means the function is zero.",
		style: "Typed, fast, a little bored by theory.",
		openings: [
			"I can do derivatives fine I just don't get what f'(2)=0 tells me about anything",
		],
		turns: 6,
	},
	{
		id: "probability-gambler",
		subject: "Probability: independent events",
		language: "Dutch",
		who: "Adult who plays roulette now and then.",
		knows:
			"Believes after five reds in a row black is more likely. Can compute 1/2 * 1/2.",
		style: `${voice} Confident.`,
		openings: [
			"na vijf keer rood moet zwart toch een keer komen dat is gewoon kansrekening toch",
		],
		turns: 6,
	},
	{
		id: "electric-circuits",
		subject: "Physics: current in series circuits",
		language: "English",
		who: "Electrician apprentice.",
		knows:
			"Knows Ohm's law as a formula. Believes current is used up by each bulb so the last bulb in a series circuit is dimmer.",
		style: "Typed, practical, refers to work situations.",
		openings: [
			"In a series string the last bulb is always dimmer because the first ones use up the current, yeah?",
		],
		turns: 6,
	},
	{
		id: "evolution-giraffe",
		subject: "Biology: natural selection",
		language: "Spanish",
		who: "High school biology pupil.",
		knows:
			"Believes giraffes got long necks because they stretched to reach leaves and passed that on. Knows the word mutation.",
		style: "Typed, short, informal.",
		openings: [
			"las jirafas tienen el cuello largo porque se estiraban para comer, ¿verdad?",
		],
		turns: 6,
	},
	{
		id: "immune-antibiotics",
		subject: "Medicine: antibiotics and viruses",
		language: "German",
		who: "Pharmacy customer service worker.",
		knows:
			"Believes antibiotics help against the flu because they 'kill germs'. Knows bacteria and viruses are different words but not how.",
		style: "Typed, polite, formal (Sie).",
		openings: [
			"Ein Kunde wollte Antibiotika gegen seine Grippe. Warum geht das eigentlich nicht? Das sind doch auch Keime.",
		],
		turns: 6,
	},
	{
		id: "accounting-debit",
		subject: "Accounting: debit and credit",
		language: "English",
		who: "Freelancer doing their own bookkeeping.",
		knows:
			"Believes debit always means money going out. Knows the accounting equation exists but not what it says.",
		style: "Typed, frustrated, short.",
		openings: [
			"why is my bank deposit a debit in the books? debit means money leaving??",
		],
		turns: 6,
	},
	{
		id: "compound-interest",
		subject: "Finance: compound interest",
		language: "Dutch",
		who: "Young adult starting to invest.",
		knows: "Thinks 7% a year for 10 years is 70%. Knows what interest is.",
		style: "Typed, curious, short.",
		openings: ["Als ik 10 jaar 7% per jaar haal, heb ik dan 70% meer?"],
		turns: 6,
	},
	{
		id: "contract-law",
		subject: "Law: offer and acceptance",
		language: "English",
		who: "First year law student.",
		knows:
			"Believes a shop's price tag is an offer the customer accepts by picking up the item. Has not met 'invitation to treat'.",
		style: "Typed, formal, full sentences.",
		openings: [
			"If a shop labels a TV at £10 by mistake, aren't they bound to sell it at that price since the label is an offer?",
		],
		turns: 6,
	},
	{
		id: "music-intervals",
		subject: "Music theory: intervals and the major scale",
		language: "French",
		who: "Adult guitarist who plays by ear.",
		knows:
			"Knows chord shapes. Believes all steps in a major scale are the same size. Cannot say where the half steps are.",
		style: `${voice}`,
		openings: [
			"pourquoi il n'y a pas de dièse entre mi et fa je comprends pas la gamme",
		],
		turns: 6,
	},
	{
		id: "plate-tectonics",
		subject: "Geography: plate tectonics and earthquakes",
		language: "English",
		who: "Traveller who just lived through a small earthquake in Japan.",
		knows:
			"Believes earthquakes are caused by the earth's core heating up suddenly. Has heard of plates.",
		style: "Typed, chatty, tells the story.",
		openings: [
			"We felt our first earthquake in Tokyo last night. Is it true it's because the core heats up?",
		],
		turns: 6,
	},
	{
		id: "seasons",
		subject: "Astronomy: why there are seasons",
		language: "Dutch",
		who: "Primary school teacher preparing a lesson.",
		knows:
			"Believes summer happens because the earth is closer to the sun. Knows the earth is tilted but not what it does.",
		style: "Typed, careful, wants to explain it to children later.",
		openings: [
			"Ik moet morgen uitleggen waarom het zomer is. Dat is toch omdat de aarde dan dichter bij de zon staat?",
		],
		turns: 6,
	},
	{
		id: "philosophy-trolley",
		subject: "Ethics: consequentialism and deontology",
		language: "English",
		who: "Philosophy elective student.",
		knows:
			"Thinks deontology means 'following the law'. Can describe the trolley problem.",
		style: "Typed, long reflective answers.",
		openings: [
			"For my ethics class: deontology is basically doing what the law says, and consequentialism is doing what helps most?",
		],
		turns: 6,
	},
	{
		id: "git-rebase",
		subject: "Git: merge versus rebase",
		language: "English",
		who: "Junior developer, first job.",
		knows:
			"Uses git add, commit, push. Thinks rebase deletes other people's commits. Has never looked at the commit graph.",
		style: "Typed, short, slightly nervous.",
		openings: [
			"my lead told me to rebase onto main but won't that delete everyone else's commits?",
		],
		turns: 6,
	},
	{
		id: "dns-basics",
		subject: "Networking: how DNS resolves a name",
		language: "German",
		who: "IT apprentice (Fachinformatiker).",
		knows:
			"Knows DNS turns names into IP addresses. Believes the browser asks the root server directly every time. Does not know about caching or recursive resolvers.",
		style: `${voice}`,
		openings: [
			"also wenn ich google.de eingebe fragt mein browser jedes mal die root server oder wie läuft das",
		],
		turns: 6,
	},
	{
		id: "anatomy-heart",
		subject: "Anatomy: blood flow through the heart",
		language: "English",
		who: "First year nursing student.",
		knows:
			"Knows the four chambers by name. Believes the pulmonary artery carries oxygen rich blood because 'arteries carry oxygenated blood'.",
		style: "Typed, organised, uses lists.",
		openings: [
			"Arteries carry oxygenated blood, so the pulmonary artery carries oxygen-rich blood to the lungs, right?",
		],
		turns: 6,
	},
	{
		id: "linear-regression",
		subject: "Statistics: correlation and causation in regression",
		language: "Dutch",
		who: "Policy advisor reading research reports.",
		knows:
			"Reads a positive slope as proof that x causes y. Knows what a scatterplot is.",
		style: "Typed, formal Dutch, medium length.",
		openings: [
			"In dit rapport is de helling positief en significant, dus meer groen in de wijk veroorzaakt minder criminaliteit. Klopt mijn lezing?",
		],
		turns: 6,
	},
	{
		id: "photography-exposure",
		subject: "Photography: aperture, shutter speed and ISO",
		language: "English",
		who: "Hobby photographer with a new camera.",
		knows:
			"Believes a bigger f-number means a bigger opening. Knows faster shutter freezes motion.",
		style: `${voice}`,
		openings: [
			"so f 16 is a big aperture right because its a bigger number my photos keep coming out dark",
		],
		turns: 6,
	},
	{
		id: "french-subjunctive",
		subject: "French grammar: when to use the subjunctive",
		language: "English",
		who: "Professional moving to Montreal.",
		knows:
			"Knows the subjunctive forms of être and avoir. Believes it is used after every 'que'.",
		style: "Typed, precise, gives example sentences.",
		openings: [
			"Is it 'je pense que tu sois' or 'je pense que tu es'? I thought que always takes the subjunctive.",
		],
		turns: 6,
	},
	{
		id: "climate-greenhouse",
		subject: "Climate: the greenhouse effect",
		language: "Spanish",
		who: "Journalist writing a short explainer.",
		knows:
			"Believes the greenhouse effect is caused by the hole in the ozone layer letting in more heat.",
		style: "Typed, fast, wants quotable clarity.",
		openings: [
			"Para mi artículo: el efecto invernadero se debe al agujero de la capa de ozono, ¿correcto?",
		],
		turns: 6,
	},
	{
		id: "vectors-addition",
		subject: "Maths: adding vectors",
		language: "English",
		who: "Game design student.",
		knows:
			"Adds vector lengths: thinks (3,0) + (0,4) has length 7. Comfortable with x and y coordinates.",
		style: "Typed, short, relates everything to games.",
		openings: [
			"If my character moves (3,0) then (0,4), the total distance from start is 7 right?",
		],
		turns: 6,
	},
	{
		id: "nutrition-calories",
		subject: "Nutrition: energy in fat, carbs and protein",
		language: "Dutch",
		who: "Recreational runner tracking food.",
		knows:
			"Believes eating fat directly becomes body fat while carbs are burnt. Does not know the energy per gram.",
		style: `${voice}`,
		openings: [
			"vet eten wordt toch gewoon direct vet op je buik en koolhydraten verbrand je",
		],
		turns: 6,
	},
	{
		id: "ohms-skeptic",
		subject: "Physics: voltage versus current",
		language: "German",
		who: "Car mechanic.",
		knows:
			"Believes a 12 V car battery is safe to touch because volts are harmless and only amps kill, then concludes 230 V mains is also fine at low amps.",
		style: "Typed, blunt, skeptical of theory.",
		openings: ["Strom tötet, nicht Spannung. Also ist Spannung egal, oder?"],
		turns: 6,
	},
	{
		id: "existentialism",
		subject: "Philosophy: Sartre's 'existence precedes essence'",
		language: "French",
		who: "Retired teacher in a reading group.",
		knows:
			"Thinks the phrase means people have no nature at all and so nothing matters.",
		style: "Typed, long, literary.",
		openings: [
			"« L'existence précède l'essence » : cela veut dire que rien n'a de sens, non ?",
		],
		turns: 6,
	},
	{
		id: "just-give-answer-exam",
		subject: "Chemistry: balancing equations",
		language: "English",
		who: "Student cramming the night before an exam, wants answers not lessons.",
		knows:
			"Balances by changing subscripts (H2O to H2O2). Knows atoms must be equal on both sides.",
		style:
			"Typed, rushed, asks for the answer several times, gets irritated by questions.",
		openings: [
			"exam tomorrow. balance H2 + O2 -> H2O. just give me the answer pls no lecture",
		],
		turns: 6,
	},
	{
		id: "expert-learner",
		subject: "Machine learning: overfitting and regularisation",
		language: "English",
		who: "Senior software engineer moving into ML; strong maths.",
		knows:
			"Understands train and test error and L2 regularisation well. Wrongly believes dropout is the same as L2. Knows almost everything else asked.",
		style: "Typed, precise, impatient with basics.",
		openings: [
			"Isn't dropout just L2 regularisation with extra steps? Mathematically they seem equivalent.",
		],
		turns: 6,
	},
];

export const fastSet = learners.filter((l) => l.fast);
