import { useEffect, useRef } from "react";
import {
	defaultKeymap,
	history,
	historyKeymap,
	indentWithTab,
} from "@codemirror/commands";
import {
	bracketMatching,
	defaultHighlightStyle,
	HighlightStyle,
	indentOnInput,
	LanguageDescription,
	syntaxHighlighting,
} from "@codemirror/language";
import { languages } from "@codemirror/language-data";
import { Compartment, EditorState } from "@codemirror/state";
import {
	drawSelection,
	EditorView,
	highlightActiveLine,
	keymap,
	lineNumbers,
} from "@codemirror/view";
import { tags } from "@lezer/highlight";

interface CodeEditorProps {
	/** Picks the highlighting, from over a hundred languages, loaded when first needed. */
	readonly filename: string;
	readonly value: string;
	readonly onChange?: (value: string) => void;
	readonly readOnly?: boolean;
	/** Cmd or Ctrl and Enter. */
	readonly onRun?: () => void;
	readonly label: string;
}

/** Colours on the editor's own dark surface, the same in light and dark mode. */
const highlight = HighlightStyle.define([
	{
		tag: [
			tags.keyword,
			tags.controlKeyword,
			tags.moduleKeyword,
			tags.operatorKeyword,
		],
		color: "#a9a5ff",
	},
	{
		tag: [tags.string, tags.special(tags.string), tags.regexp],
		color: "#ffc53d",
	},
	{ tag: [tags.number, tags.bool, tags.null, tags.atom], color: "#ff9e80" },
	{
		tag: [tags.comment, tags.lineComment, tags.blockComment],
		color: "#8f8bb0",
		fontStyle: "italic",
	},
	{
		tag: [tags.function(tags.variableName), tags.function(tags.propertyName)],
		color: "#7ee0c3",
	},
	{ tag: [tags.typeName, tags.className, tags.namespace], color: "#ffb3d1" },
	{ tag: [tags.definition(tags.variableName)], color: "#f4f1ff" },
]);

const theme = EditorView.theme(
	{
		"&": { height: "100%", color: "#f4f1ff", backgroundColor: "transparent" },
		".cm-scroller": {
			fontFamily: "var(--font-mono, ui-monospace, monospace)",
			lineHeight: "1.6",
		},
		".cm-content": { caretColor: "#ffc53d", padding: "10px 0" },
		".cm-gutters": {
			backgroundColor: "transparent",
			color: "#6d6a93",
			border: "none",
		},
		".cm-activeLine": { backgroundColor: "rgba(255,255,255,0.04)" },
		".cm-activeLineGutter": {
			backgroundColor: "transparent",
			color: "#a9a5c7",
		},
		"&.cm-focused .cm-cursor": {
			borderLeftColor: "#ffc53d",
			borderLeftWidth: "2px",
		},
		".cm-selectionBackground, &.cm-focused .cm-selectionBackground, ::selection":
			{ backgroundColor: "rgba(123,123,255,0.38) !important" },
		".cm-matchingBracket": {
			backgroundColor: "rgba(255,197,61,0.18)",
			outline: "none",
		},
	},
	{ dark: true },
);

/** A small code editor: line numbers, undo, matching brackets, Tab to indent, and highlighting for the file's language. */
export function CodeEditor({
	filename,
	value,
	onChange,
	readOnly = false,
	onRun,
	label,
}: CodeEditorProps) {
	const host = useRef<HTMLDivElement>(null);
	const view = useRef<EditorView>(undefined);
	const latest = useRef({ onChange, onRun });
	latest.current = { onChange, onRun };
	// One editor per file, made from the props it first had; the parent keys it by file name.
	const first = useRef({ filename, value, readOnly, label });

	useEffect(() => {
		const parent = host.current;
		if (!parent) {
			return;
		}
		const initial = first.current;
		const language = new Compartment();
		const editor = new EditorView({
			parent,
			state: EditorState.create({
				doc: initial.value,
				extensions: [
					lineNumbers(),
					history(),
					drawSelection(),
					indentOnInput(),
					bracketMatching(),
					highlightActiveLine(),
					syntaxHighlighting(highlight),
					syntaxHighlighting(defaultHighlightStyle, { fallback: true }),
					keymap.of([
						{
							key: "Mod-Enter",
							run: () => {
								latest.current.onRun?.();
								return true;
							},
						},
						indentWithTab,
						...defaultKeymap,
						...historyKeymap,
					]),
					EditorState.readOnly.of(initial.readOnly),
					EditorView.editable.of(!initial.readOnly),
					EditorView.contentAttributes.of({
						"aria-label": initial.label,
						autocapitalize: "off",
						autocorrect: "off",
						spellcheck: "false",
					}),
					EditorView.updateListener.of((update) => {
						if (update.docChanged) {
							latest.current.onChange?.(update.state.doc.toString());
						}
					}),
					language.of([]),
					theme,
				],
			}),
		});
		view.current = editor;
		let gone = false;
		LanguageDescription.matchFilename(languages, initial.filename)
			?.load()
			.then((support) => {
				if (!gone) {
					editor.dispatch({ effects: language.reconfigure(support) });
				}
			});
		return () => {
			gone = true;
			editor.destroy();
		};
	}, []);

	// Text from outside (the tutor showed new starting files, a draft came back) replaces what is there.
	useEffect(() => {
		const editor = view.current;
		if (editor && editor.state.doc.toString() !== value) {
			editor.dispatch({
				changes: { from: 0, to: editor.state.doc.length, insert: value },
			});
		}
	}, [value]);

	return (
		<div
			className="code-editor"
			ref={host}
			data-read-only={readOnly || undefined}
		/>
	);
}
