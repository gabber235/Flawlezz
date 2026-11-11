import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import { TutorText } from "./TutorText.tsx";

const html = (text: string) => renderToStaticMarkup(<TutorText text={text} />);

describe("TutorText", () => {
  test("renders plain markdown", () => {
    const out = html("Hi **there**, *friend*.\n\n- one\n- two");
    expect(out).toContain("<strong>there</strong>");
    expect(out).toContain("<em>friend</em>");
    expect(out).toContain("<li>one</li>");
  });

  test("highlights key terms marked with ==", () => {
    expect(html("The ==standard error== shrinks.")).toContain('<mark class="term">standard error</mark>');
  });

  test("leaves == alone inside code", () => {
    expect(html("Write `a == b` in code.")).toContain("<code>a == b</code>");
  });

  test("renders LaTeX inline and as a block", () => {
    expect(html("Energy is $E = mc^2$.")).toContain('class="katex"');
    expect(html("$$\n\\frac{a}{b}\n$$")).toContain('class="katex-display"');
    // Models often write a block formula on one line.
    expect(html("So:\n\n$$\\frac{a}{b}$$\n\nThen.")).toContain('class="katex-display"');
    expect(html("Inline $$x$$ stays inline.")).not.toContain('class="katex-display"');
  });

  test("colours and quiets text", () => {
    expect(html("This is :coral[wrong] and this :mint[right], :soft[by the way].")).toContain('<span class="tone-coral">wrong</span>');
    expect(html(":mint[right]")).toContain('<span class="tone-mint">right</span>');
    expect(html(":soft[by the way]")).toContain('<span class="soft">by the way</span>');
    expect(html(":pill[19 days to go]")).toContain('<span class="pill">19 days to go</span>');
  });

  test("makes key points prominent and asides quiet", () => {
    const out = html(":::key\nSpread shrinks as samples grow.\n:::\n\n:::aside\nOnly a few minutes? Ask for a quick refresher.\n:::");
    expect(out).toContain('<div class="key"><p>Spread shrinks as samples grow.</p></div>');
    expect(out).toContain('<div class="aside"><p>Only a few minutes? Ask for a quick refresher.</p></div>');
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
    expect(html("[docs](https://example.com)")).toContain('href="https://example.com"');
    const out = html("![a cat](https://tracker.example/cat.png)");
    expect(out).not.toContain("<img");
    expect(out).toContain("a cat");
  });

  test("headings become a lead line, not a page title", () => {
    expect(html("# Big idea\nDetails.")).toContain('<p class="lead">Big idea</p>');
  });
});
