import { memo, type ComponentProps } from "react";
import Markdown, { type Components } from "react-markdown";
import rehypeKatex from "rehype-katex";
import remarkDirective from "remark-directive";
import remarkGfm from "remark-gfm";
import remarkMath from "remark-math";
import type { Paragraph, PhrasingContent, Root, RootContent, Text } from "mdast";
import { findAndReplace } from "mdast-util-find-and-replace";
import { visit, SKIP } from "unist-util-visit";
import "katex/dist/katex.min.css";
import { openInBrowser } from "../platform.ts";
import "./tutor-text.css";

/**
 * The tutor's styles, by directive name, with the class each renders as. The tutor's system
 * prompt teaches the same names (engine/src/tutor-voice.ts); keep the two in step.
 */
const inlineStyles: Readonly<Record<string, string>> = {
  soft: "soft",
  pill: "pill",
  kick: "kick",
  coral: "tone-coral",
  mint: "tone-mint",
  sun: "tone-sun",
  primary: "tone-primary",
};
const blockStyles: Readonly<Record<string, string>> = { key: "key", aside: "aside" };

/**
 * A tutor reply: Markdown with LaTeX (`$x$`, `$$x$$`), `==key terms==`, and directives that
 * colour or quiet text (`:coral[...]`, `:soft[...]`) or set a block apart (`:::key`, `:::aside`).
 * Raw HTML shows as text, images as their description, and links open in the browser.
 * Anything half written, as while a reply streams in, renders as far as it can.
 */
export const TutorText = memo(function TutorText({ text }: { text: string }) {
  return (
    <div className="tutor-text">
      <Markdown remarkPlugins={remarkPlugins} rehypePlugins={rehypePlugins} components={components}>
        {text}
      </Markdown>
    </div>
  );
});

function remarkTutorStyles() {
  return (tree: Root) => {
    styleDirectives(tree);
    blockLoneFormulas(tree);
    findAndReplace(tree, [
      /==([^=\n](?:[^\n]*?[^=\n])?)==/g,
      (_: string, term: string) => ({ type: "mark", children: [{ type: "text", value: term }], data: { hName: "mark", hProperties: { className: ["term"] } } }) as unknown as PhrasingContent,
    ]);
  };
}

/** A paragraph holding only a formula, as models often write `$$x$$` on one line, shows it as a block. */
function blockLoneFormulas(tree: Root) {
  visit(tree, "paragraph", (node) => {
    const [only] = node.children;
    if (node.children.length !== 1 || only?.type !== "inlineMath") return;
    // rehype-katex renders display mode for this class; remark-math set "math-inline".
    only.data = { ...only.data, hProperties: { ...only.data?.hProperties, className: ["language-math", "math-display"] } };
  });
}

/** Gives known directives their element and class. Unknown ones turn back into their words. */
function styleDirectives(tree: Root) {
  visit(tree, (node, index, parent) => {
    if (node.type !== "textDirective" && node.type !== "leafDirective" && node.type !== "containerDirective") return;
    const style = (node.type === "containerDirective" ? blockStyles : inlineStyles)[node.name];
    if (style && node.type !== "leafDirective") {
      node.data = { hName: node.type === "containerDirective" ? "div" : "span", hProperties: { className: [style] } };
      return;
    }
    if (!parent || index === undefined) return;
    const words = node.children as RootContent[];
    // Text such as "note:this" parses as a directive with no label; give its colon back.
    const replacement: RootContent[] =
      node.type === "textDirective" ? (words.length > 0 ? words : [{ type: "text", value: `:${node.name}` } satisfies Text]) : node.type === "leafDirective" ? [{ type: "paragraph", children: words as PhrasingContent[] } satisfies Paragraph] : words;
    parent.children.splice(index, 1, ...(replacement as never[]));
    return [SKIP, index];
  });
}

const remarkPlugins = [remarkGfm, remarkMath, remarkDirective, remarkTutorStyles];
const rehypePlugins = [[rehypeKatex, { throwOnError: false, strict: "ignore" }]] as ComponentProps<typeof Markdown>["rehypePlugins"];

/** Headings would shout in a chat; they become the lead line instead. */
const Lead = ({ children }: { children?: React.ReactNode }) => <p className="lead">{children}</p>;

const components: Components = {
  h1: Lead,
  h2: Lead,
  h3: Lead,
  h4: Lead,
  h5: Lead,
  h6: Lead,
  a: ({ href, children }) => (
    <a
      href={href}
      onClick={(event) => {
        event.preventDefault();
        if (href) void openInBrowser(href);
      }}
    >
      {children}
    </a>
  ),
  // Loading pictures from anywhere the model names would leak what the learner reads.
  img: ({ alt }) => (alt ? <span className="soft">{alt}</span> : null),
};
