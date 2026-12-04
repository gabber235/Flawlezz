// biome-ignore-all lint/style/useFilenamingConvention: the test is named after TutorText.tsx, the component it tests
import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import {
	CardDraftsContext,
	TutorText,
	type LockedAnswer,
} from "./TutorText.tsx";
import { noop } from "../noop.ts";

const html = (text: string, active = false) =>
	renderToStaticMarkup(
		<TutorText text={text} onSay={active ? noop : undefined} />,
	).replaceAll(">\n<", "><");

/** The card's Lock in button, pressable. */
const openLockIn = /<button class="press-button" type="submit">Lock in/;

/** The card's I don't know button, marked as what the learner said. */
const markedDontKnow = /<button[^>]*data-heard="true"[^>]*>I don&#x27;t know/;

describe("TutorText", () => {
	test("renders plain markdown", () => {
		const out = html("Hi **there**, *friend*.\n\n- one\n- two");
		expect(out).toContain("<strong>there</strong>");
		expect(out).toContain("<em>friend</em>");
		expect(out).toContain("<li>one</li>");
	});

	test("highlights key terms marked with ==", () => {
		expect(html("The ==standard error== shrinks.")).toContain(
			'<mark class="term">standard error</mark>',
		);
	});

	test("leaves == alone inside code", () => {
		expect(html("Write `a == b` in code.")).toContain("<code>a == b</code>");
	});

	test("renders LaTeX inline and as a block", () => {
		expect(html("Energy is $E = mc^2$.")).toContain('class="katex"');
		// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
		expect(html("$$\n\\frac{a}{b}\n$$")).toContain('class="katex-display"');
		// Models often write a block formula on one line.
		expect(html("So:\n\n$$\\frac{a}{b}$$\n\nThen.")).toContain(
			'class="katex-display"',
		);
		expect(html("Inline $$x$$ stays inline.")).not.toContain(
			'class="katex-display"',
		);
	});

	test("colours and quiets text", () => {
		expect(
			html("This is :coral[wrong] and this :mint[right], :soft[by the way]."),
		).toContain('<span class="tone-coral">wrong</span>');
		expect(html(":mint[right]")).toContain(
			'<span class="tone-mint">right</span>',
		);
		expect(html(":soft[by the way]")).toContain(
			'<span class="soft">by the way</span>',
		);
		expect(html(":pill[19 days to go]")).toContain(
			'<span class="pill">19 days to go</span>',
		);
		expect(html(":kick[3 of 3]\nA question.")).toContain(
			'<span class="kick">3 of 3</span>',
		);
	});

	test("talk shares one bubble; a lead line and asides sit outside it", () => {
		const out = html(
			"# Welcome back.\n\nFirst line.\n\nSecond line.\n\n:::aside\nOnly a few minutes? Ask for a quick refresher.\n:::",
		);
		expect(out).toBe(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			'<div class="tutor-text"><p class="lead">Welcome back.</p><div class="say"><p>First line.</p><p>Second line.</p></div><div class="aside"><p>Only a few minutes? Ask for a quick refresher.</p></div></div>',
		);
	});

	test("a line of dashes starts a new bubble", () => {
		expect(html("Context.\n\n---\n\n:kick[1 of 3]\nThe question?")).toBe(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			'<div class="tutor-text"><div class="say"><p>Context.</p></div><div class="say"><p><span class="kick">1 of 3</span>The question?</p></div></div>',
		);
	});

	test("lines the tutor writes one under the other stay on their own lines", () => {
		const out = html(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			":::card[Exam]\n**Statistics exam** :pill[5 December]\nCovers: week 3\n:::",
		);
		expect(out).toContain(
			'<span class="pill">5 December</span><br/>\nCovers: week 3',
		);
	});

	test("a card stands on its own, with its label and a button", () => {
		const out = html(
			":::card[Up next]\n**p values**\n\n:button[Continue]\n:::\n\nAfter.",
			true,
		);
		expect(out).toContain(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			'<div class="card"><p class="kick">Up next</p><p><strong>p values</strong></p><p><button class="press-button tutor-button" type="button">Continue</button></p></div><div class="say"><p>After.</p></div>',
		);
	});

	test("buttons of an older message cannot be pressed", () => {
		expect(html(":button[Continue]")).toContain("disabled");
	});

	test("detail folds away under its question, outside the bubble", () => {
		expect(
			html("Short answer.\n\n:::more[Why does this work?]\nBecause.\n:::"),
		).toBe(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			'<div class="tutor-text"><div class="say"><p>Short answer.</p></div><details class="more"><summary>Why does this work?</summary><p>Because.</p></details></div>',
		);
		expect(html(":::more\nBecause.\n:::")).toContain("<summary>More</summary>");
	});

	test("a key point is a card too", () => {
		expect(html(":::key\nSpread shrinks.\n:::")).toContain(
			'<div class="card"><p>Spread shrinks.</p></div>',
		);
	});

	test("keeps the words of a directive it does not know", () => {
		expect(html("Say :wobble[hello] now.")).toContain("hello");
		expect(html(":::wobble\nstill here\n:::")).toContain("still here");
	});

	test("does not eat colons in ordinary text", () => {
		expect(html("Mix it 3:2, at 10:30.")).toContain("Mix it 3:2, at 10:30.");
		expect(html("Remember:this one.")).toContain("Remember:this one.");
	});

	test("never renders raw HTML", () => {
		const out = html('<img src=x onerror="alert(1)"> <b>bold</b>');
		expect(out).not.toContain("<img");
		expect(out).not.toContain("<b>");
	});

	test("renders a half streamed reply without breaking", () => {
		expect(() => html(":::key\nHalf of a **bold")).not.toThrow();
		expect(() => html("The sum $\\frac{1}{")).not.toThrow();
	});

	test("links open in the browser and pictures stay unloaded", () => {
		expect(html("[docs](https://example.com)")).toContain(
			'href="https://example.com"',
		);
		const out = html("![a cat](https://tracker.example/cat.png)");
		expect(out).not.toContain("<img");
		expect(out).toContain("a cat");
	});

	test("headings become a lead line, not a page title", () => {
		expect(html("# Big idea\nDetails.")).toContain(
			'<p class="lead">Big idea</p>',
		);
	});

	test("while the learner talks, the open card shows it listens and fills in what it heard", () => {
		const ask = ":::ask[Your guess]{#q1 answer=number}\nBy what factor?\n:::";
		const card = (heard?: {
			ask: string;
			draft?: string;
			dontKnow?: true;
			locking?: true;
		}) =>
			renderToStaticMarkup(
				<CardDraftsContext.Provider
					value={{ heard, saved: { q1: { text: "9" } } }}
				>
					<TutorText text={ask} onAnswer={async () => true} />
				</CardDraftsContext.Provider>,
			);

		const listening = card({ ask: "q1" });
		expect(listening).toContain("Listening for your answer");
		expect(listening).toContain('value="9"');
		expect(listening).toContain("or say “lock it in”");
		expect(listening).not.toContain("data-heard");

		const filled = card({ ask: "q1", draft: "2" });
		expect(filled).toContain('value="2"');
		expect(filled).toContain('data-heard="true"');

		const unsure = card({ ask: "q1", dontKnow: true });
		expect(unsure).toContain('value=""');
		expect(unsure).toMatch(markedDontKnow);

		const locking = card({ ask: "q1", draft: "2", locking: true });
		expect(locking).toContain("Locking in");
		expect(locking).not.toContain("Listening for your answer");
		expect(locking).toContain("disabled");
		expect(locking).not.toContain("or say “lock it in”");

		for (const quiet of [card(), card({ ask: "q2", draft: "7" })]) {
			expect(quiet).not.toContain("Listening for your answer");
			expect(quiet).not.toContain("lock it in");
			expect(quiet).toContain('value="9"');
		}
	});

	test("an I don't know kept when the learner stopped talking stays marked, and Lock in can lock it", () => {
		const ask = ":::ask[Your guess]{#q1 answer=number}\nBy what factor?\n:::";
		const kept = renderToStaticMarkup(
			<CardDraftsContext.Provider value={{ saved: { q1: { dontKnow: true } } }}>
				<TutorText text={ask} onAnswer={async () => true} />
			</CardDraftsContext.Provider>,
		);
		expect(kept).toContain('value=""');
		expect(kept).toMatch(markedDontKnow);
		expect(kept).not.toContain("Listening for your answer");
		expect(kept).toMatch(openLockIn);

		// A typed draft from before leaves the button unmarked.
		const typed = renderToStaticMarkup(
			<CardDraftsContext.Provider value={{ saved: { q1: { text: "4" } } }}>
				<TutorText text={ask} onAnswer={async () => true} />
			</CardDraftsContext.Provider>,
		);
		expect(typed).toContain('value="4"');
		expect(typed).not.toMatch(markedDontKnow);
	});

	test("an ask block draws an answer box with a lock and I don't know", () => {
		const ask =
			":::ask[1 of 3]{#q1 answer=number}\nBy what factor does the SE shrink?\n:::";
		const open = renderToStaticMarkup(
			<TutorText text={ask} onAnswer={async () => true} />,
		);
		expect(open).toContain(
			'<div class="ask"><p class="kick">1 of 3</p><p>By what factor does the SE shrink?</p><form class="ask-form">',
		);
		// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
		expect(open).toContain('inputMode="decimal"');
		expect(open).toContain("Lock in");
		expect(open).toContain("I don&#x27;t know");
		expect(open).not.toContain('disabled="" inputMode');

		const answers = new Map<string, LockedAnswer>([["q1", { text: "2" }]]);
		const locked = renderToStaticMarkup(
			<TutorText text={ask} answers={answers} />,
		);
		expect(locked).toContain('data-locked="true"');
		expect(locked).toContain('<span class="ask-answer">2</span>');
		expect(locked).not.toContain("<form");

		const unsure = renderToStaticMarkup(
			<TutorText
				text={ask}
				answers={new Map([["q1", { text: "", dontKnow: true }]])}
			/>,
		);
		expect(unsure).toContain("Not sure yet, and that&#x27;s fine");
	});

	test("an ask that cannot be answered now shows its box disabled", () => {
		expect(
			// biome-ignore lint/security/noSecrets: expected markup in a test, not a secret
			renderToStaticMarkup(<TutorText text={":::ask{#q2}\nWhy?\n:::"} />),
		).toContain('disabled=""');
	});

	test("a claim from general knowledge carries its mark and says so in words", () => {
		expect(html("It is about :unsourced[95% of the time] right.")).toContain(
			'<span class="unsourced" title="From general knowledge, not from your material or a source">95% of the time</span>',
		);
	});
});
