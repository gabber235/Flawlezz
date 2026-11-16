import {
	createContext,
	memo,
	useContext,
	useMemo,
	type ComponentProps,
	type ReactNode,
} from "react";
import { AskCard } from "./AskCard.tsx";
import type { AnswerDraft, HeardAnswer, Verdict } from "@flawlezz/protocol";
import Markdown, { type Components } from "react-markdown";
import rehypeKatex from "rehype-katex";
import remarkBreaks from "remark-breaks";
import remarkDirective from "remark-directive";
import remarkGfm from "remark-gfm";
import remarkMath from "remark-math";
import type {
	Paragraph,
	Parents,
	PhrasingContent,
	Root,
	RootContent,
	Text,
} from "mdast";
import { findAndReplace } from "mdast-util-find-and-replace";
import { visit, SKIP, type ActionTuple } from "unist-util-visit";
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
	unsourced: "unsourced",
};

/** Blocks that stand on their own instead of inside the talk bubble. */
const blockStyles: Readonly<Record<string, string>> = {
	card: "card",
	key: "card",
	aside: "aside",
	more: "more",
	ask: "ask",
};

interface TutorTextProps {
	readonly text: string;
	/** Sends a button's words as the learner's reply. Without it, buttons show but cannot be pressed. */
	readonly onSay?: ((text: string) => void) | undefined;
	/** Locks in an answer to an ask block. Without it, open questions show but cannot be answered. */
	readonly onAnswer?:
		| ((ask: string, answer: LockedAnswer) => Promise<boolean>)
		| undefined;
	/** Answers already locked in, by ask name. */
	readonly answers?: ReadonlyMap<string, LockedAnswer>;
}

const SayContext = createContext<((text: string) => void) | undefined>(
	undefined,
);

const AnswerContext = createContext<{
	onAnswer?: TutorTextProps["onAnswer"];
	answers?: TutorTextProps["answers"];
}>({});

function remarkTutorStyles() {
	return (tree: Root) => {
		styleDirectives(tree);
		blockLoneFormulas(tree);
		findAndReplace(tree, [
			/[=]=([^=\n](?:[^\n]*?[^=\n])?)==/g,
			(_: string, term: string) =>
				({
					type: "mark",
					children: [{ type: "text", value: term }],
					data: { hName: "mark", hProperties: { className: ["term"] } },
				}) as unknown as PhrasingContent,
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
		const standsAlone =
			node.type === "heading" ||
			(node.type === "containerDirective" && node.name in blockStyles);
		if (standsAlone) {
			bubble = undefined;
			placed.push(node);
			continue;
		}
		if (!bubble) {
			bubble = { children: [] };
			placed.push({
				type: "say",
				children: bubble.children,
				data: { hName: "div", hProperties: { className: ["say"] } },
			} as unknown as RootContent);
		}
		bubble.children.push(node);
	}
	tree.children = placed;
}

/** A paragraph holding only a formula, as models often write `$$x$$` on one line, shows it as a block. */
function blockLoneFormulas(tree: Root) {
	visit(tree, "paragraph", (node) => {
		const [only] = node.children;
		if (node.children.length !== 1 || only?.type !== "inlineMath") {
			return;
		}
		// rehype-katex renders display mode for this class; remark-math set "math-inline".
		only.data = {
			...only.data,
			hProperties: {
				...only.data?.hProperties,
				className: ["language-math", "math-display"],
			},
		};
	});
}

type TextDirective = Extract<RootContent, { type: "textDirective" }>;

type LeafDirective = Extract<RootContent, { type: "leafDirective" }>;

type ContainerDirective = Extract<RootContent, { type: "containerDirective" }>;

type Directive = TextDirective | LeafDirective | ContainerDirective;

/** Gives known directives their element and class. Unknown ones turn back into their words. */
function styleDirectives(tree: Root) {
	visit(tree, (node, index, parent) => {
		if (node.type === "textDirective") {
			if (node.name === "button") {
				return styleButton(node);
			}
			const style = inlineStyles[node.name];
			if (style) {
				return styleInline(node, style, index, parent);
			}
		} else if (node.type === "containerDirective") {
			const style = blockStyles[node.name];
			if (style) {
				return styleBlock(node, style);
			}
		} else if (node.type !== "leafDirective") {
			return;
		}
		return unwrapDirective(node, index, parent);
	});
}

function styleButton(node: TextDirective) {
	node.data = {
		hName: "button",
		hProperties: {
			className: ["press-button", "tutor-button"],
			type: "button",
		},
	};
}

function styleInline(
	node: TextDirective,
	style: string,
	index: number | undefined,
	parent: Parents | undefined,
) {
	// A claim from the tutor's general knowledge says so in words too, not only in its look.
	const title =
		node.name === "unsourced"
			? {
					title: "From general knowledge, not from your material or a source",
				}
			: {};
	node.data = {
		hName: "span",
		hProperties: { className: [style], ...title },
	};
	// A kick shows on its own line already; the line break written after it would leave a gap.
	if (
		node.name === "kick" &&
		index !== undefined &&
		parent?.children[index + 1]?.type === "break"
	) {
		parent.children.splice(index + 1, 1);
	}
}

function styleBlock(node: ContainerDirective, style: string) {
	const folds = node.name === "more";
	// An ask carries its name and answer type to the card that draws its answer box.
	const ask =
		node.name === "ask"
			? {
					dataAsk: node.attributes?.id ?? "",
					dataAnswer: node.attributes?.answer ?? "text",
				}
			: {};
	node.data = {
		hName: folds ? "details" : "div",
		hProperties: { className: [style], ...ask },
	};
	// The label, `:::card[Up next]`, is a card's kick line and a fold's question.
	const [label] = node.children;
	const labelled =
		label?.type === "paragraph" &&
		label.data !== undefined &&
		"directiveLabel" in label.data;
	if (labelled) {
		label.data = {
			...label.data,
			hName: folds ? "summary" : "p",
			hProperties: folds ? {} : { className: ["kick"] },
		};
	} else if (folds) {
		node.children.unshift({
			type: "paragraph",
			children: [{ type: "text", value: "More" }],
			data: { hName: "summary" },
		});
	}
}

/** An unknown directive turns back into its words. */
function unwrapDirective(
	node: Directive,
	index: number | undefined,
	parent: Parents | undefined,
): ActionTuple | undefined {
	if (!parent || index === undefined) {
		return;
	}
	parent.children.splice(index, 1, ...(wordsOf(node) as never[]));
	return [SKIP, index];
}

/** The words of a directive, as a paragraph when it stood on its own line. */
function wordsOf(node: Directive): RootContent[] {
	const words = node.children as RootContent[];
	if (node.type === "leafDirective") {
		return [
			{
				type: "paragraph",
				children: words as PhrasingContent[],
			} satisfies Paragraph,
		];
	}
	// Text such as "note:this" parses as a directive with no label; give its colon back.
	if (node.type === "textDirective" && words.length === 0) {
		return [{ type: "text", value: `:${node.name}` } satisfies Text];
	}
	return words;
}

// A line break the tutor writes shows as one: it writes cards and lists of steps line by line.
const remarkPlugins = [
	remarkGfm,
	remarkBreaks,
	remarkMath,
	remarkDirective,
	remarkTutorStyles,
];

const rehypePlugins = [
	[rehypeKatex, { throwOnError: false, strict: "ignore" }],
] as ComponentProps<typeof Markdown>["rehypePlugins"];

/** Headings would shout in a chat; they become the lead line instead. */
const Lead = ({ children }: { children?: ReactNode }) => (
	<p className="lead">{children}</p>
);

/** The text in a button, as the words pressing it says. */
function textOf(node: ReactNode): string {
	if (typeof node === "string" || typeof node === "number") {
		return String(node);
	}
	return Array.isArray(node) ? node.map(textOf).join("") : "";
}

/** A reply the tutor offers: pressing it says its words. */
function TutorButton({
	children,
	className,
}: {
	children?: ReactNode;
	className?: string | undefined;
}) {
	const say = useContext(SayContext);
	return (
		<button
			className={className}
			type="button"
			disabled={!say}
			onClick={() => say?.(textOf(children))}
		>
			{children}
		</button>
	);
}

/** Connects an ask block to the chat's answers. */
function AskSlot({
	name,
	kind,
	children,
}: {
	name: string;
	kind: string;
	children?: ReactNode;
}) {
	const { onAnswer, answers } = useContext(AnswerContext);
	const { heard, saved, onDraft } = useContext(CardDraftsContext);
	const draft = saved?.[name]?.text;
	return (
		<AskCard
			kind={kind === "number" || kind === "long" ? kind : "text"}
			answer={answers?.get(name)}
			onAnswer={
				name && onAnswer ? (answer) => onAnswer(name, answer) : undefined
			}
			{...(heard?.ask === name ? { heard } : {})}
			{...(draft !== undefined ? { saved: draft } : {})}
			{...(name && onDraft
				? { onDraft: (text: string) => onDraft(name, text) }
				: {})}
		>
			{children}
		</AskCard>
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
	div: ({ node, className, children }) => {
		if (className !== "ask") {
			return <div className={className}>{children}</div>;
		}
		const name = String(node?.properties?.dataAsk ?? "");
		const kind = String(node?.properties?.dataAnswer ?? "text");
		return (
			<AskSlot name={name} kind={kind}>
				{children}
			</AskSlot>
		);
	},
	a: ({ href, children }) => (
		<a
			href={href}
			onClick={(event) => {
				event.preventDefault();
				if (href) {
					openInBrowser(href);
				}
			}}
		>
			{children}
		</a>
	),
	// Loading pictures from anywhere the model names would leak what the learner reads.
	img: ({ alt }) => (alt ? <span className="soft">{alt}</span> : null),
};

/** The cards' drafts: saved ones by ask name, the live one while the learner talks, and how to save typing. */
export interface CardDrafts {
	readonly heard?: HeardAnswer | undefined;
	readonly saved?: Readonly<Record<string, AnswerDraft>> | undefined;
	readonly onDraft?: ((ask: string, text: string) => void) | undefined;
}

/** A context of its own, so drafts and live words reach only the cards, not every message. */
export const CardDraftsContext = createContext<CardDrafts>({});

/** A locked answer to an ask block, by the block's name. */
export interface LockedAnswer {
	readonly text: string;
	readonly dontKnow?: boolean;
	/** The tutor's verdict, when the answer earned one. */
	readonly verdict?: Verdict | undefined;
}

/**
 * A tutor reply, composed rather than one bubble: a `# lead` line and `:::aside` notes sit on the
 * background, `:::card[Label]` blocks stand out as cards (with `:button[...]` replies),
 * `:::more[Question]` folds detail away, and the rest is talk, grouped into bubbles (`---` starts a new one). Inside, Markdown with LaTeX (`$x$`, `$$x$$`), `==key terms==`,
 * and directives that colour or quiet text (`:coral[...]`, `:soft[...]`, `:pill[...]`, `:kick[...]`).
 * Raw HTML shows as text, images as their description, and links open in the browser.
 * Anything half written, as while a reply streams in, renders as far as it can.
 */
export const TutorText = memo(function TutorReply({
	text,
	onSay,
	onAnswer,
	answers,
}: TutorTextProps) {
	const answering = useMemo(() => ({ onAnswer, answers }), [onAnswer, answers]);
	return (
		<SayContext.Provider value={onSay}>
			<AnswerContext.Provider value={answering}>
				<div className="tutor-text">
					<Markdown
						remarkPlugins={remarkPlugins}
						rehypePlugins={rehypePlugins}
						components={components}
					>
						{text}
					</Markdown>
				</div>
			</AnswerContext.Provider>
		</SayContext.Provider>
	);
});
