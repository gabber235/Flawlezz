import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import { LiveWords } from "./Listening.tsx";

describe("LiveWords", () => {
  test("marks the words the answer came from, the newest time they were said", () => {
    const out = renderToStaticMarkup(<LiveWords words="two, or maybe two then" mark="two" />);
    expect(out).toContain("two, or maybe <mark class=\"voice-mark\">two</mark> then");
  });

  test("shows the words plainly without a mark, or when the mark is not in them", () => {
    expect(renderToStaticMarkup(<LiveWords words="um, two" />)).toContain(">um, two</p>");
    expect(renderToStaticMarkup(<LiveWords words="um, two" mark="three" />)).toContain(">um, two</p>");
  });
});
