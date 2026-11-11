import { createContext, memo, useContext, type ComponentProps, type ReactNode } from "react";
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
/** Blocks that stand on their own instead of inside the talk bubble. */
const blockStyles: Readonly<Record<string, string>> = { card: "card", key: "card", aside: "aside", more: "more" };

interface TutorTextProps {
  readonly text: string;
  /** Sends a button's words as the learner's reply. Without it, buttons show but cannot be pressed. */
  readonly onSay?: (text: string) => void;
}

const SayContext = createContext<((text: string) => void) | undefined>(undefined);

/**
 * A tutor reply, composed rather than one bubble: a `# lead` line and `:::aside` notes sit on the
 * background, `:::card[Label]` blocks stand out as cards (with `:button[...]` replies),
 * `:::more[Question]` folds detail away, and the rest is talk, grouped into bubbles (`---` starts a new one). Inside, Markdown with LaTeX (`$x$`, `$$x$$`), `==key terms==`,
 * and directives that colour or quiet text (`:coral[...]`, `:soft[...]`, `:pill[...]`, `:kick[...]`).
 * Raw HTML shows as text, images as their description, and links open in the browser.
 * Anything half written, as while a reply streams in, renders as far as it can.
 */
export const TutorText = memo(function TutorText({ text, onSay }: TutorTextProps) {
  return (
    <SayContext.Provider value={onSay}>
      <div className="tutor-text">
        <Markdown remarkPlugins={remarkPlugins} rehypePlugins={rehypePlugins} components={components}>
          {text}
        </Markdown>
      </div>
    </SayContext.Provider>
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
    placeBlocks(tree);
  };
}

/** Groups each run of talk into one bubble; leads, cards and asides stay on their own. */
function placeBlocks(tree: Root) {
  const placed: RootContent[] = [];
  let bubble: { children: RootContent[] } | undefined;
  for (const node of tree.children) {
    // `---` ends a bubble, so the next talk starts a new one.
    if (node.type === "thematicBreak") {
      bubble = undefined;
      continue;
    }
    const standsAlone = node.type === "heading" || (node.type === "containerDirective" && node.name in blockStyles);
    if (standsAlone) {
      bubble = undefined;
      placed.push(node);
      continue;
    }
    if (!bubble) {
      bubble = { children: [] };
      placed.push({ type: "say", children: bubble.children, data: { hName: "div", hProperties: { className: ["say"] } } } as unknown as RootContent);
    }
    bubble.children.push(node);
  }
  tree.children = placed;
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
    if (node.type === "textDirective" && node.name === "button") {
      node.data = { hName: "button", hProperties: { className: ["press-button", "tutor-button"], type: "button" } };
      return;
    }
    const style = (node.type === "containerDirective" ? blockStyles : inlineStyles)[node.name];
    if (style && node.type === "textDirective") {
      node.data = { hName: "span", hProperties: { className: [style] } };
      return;
    }
    if (style && node.type === "containerDirective") {
      const folds = node.name === "more";
      node.data = { hName: folds ? "details" : "div", hProperties: { className: [style] } };
      // The label, `:::card[Up next]`, is a card's kick line and a fold's question.
      const [label] = node.children;
      const labelled = label?.type === "paragraph" && label.data !== undefined && "directiveLabel" in label.data;
      if (labelled) label.data = { ...label.data, hName: folds ? "summary" : "p", hProperties: folds ? {} : { className: ["kick"] } };
      else if (folds) node.children.unshift({ type: "paragraph", children: [{ type: "text", value: "More" }], data: { hName: "summary" } });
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
const Lead = ({ children }: { children?: ReactNode }) => <p className="lead">{children}</p>;

/** A reply the tutor offers: pressing it says its words. */
function TutorButton({ children, className }: { children?: ReactNode; className?: string }) {
  const say = useContext(SayContext);
  const words = (node: ReactNode): string => (typeof node === "string" || typeof node === "number" ? String(node) : Array.isArray(node) ? node.map(words).join("") : "");
  return (
    <button className={className} type="button" disabled={!say} onClick={() => say?.(words(children))}>
      {children}
    </button>
  );
}

const components: Components = {
  h1: Lead,
  h2: Lead,
  h3: Lead,
  h4: Lead,
  h5: Lead,
  h6: Lead,
  button: TutorButton,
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
