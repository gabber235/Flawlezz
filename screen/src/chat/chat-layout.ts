import type { Root, RootContent } from "mdast";
import remarkDirective from "remark-directive";
import remarkParse from "remark-parse";
import { unified } from "unified";

/** One appearance of a named block: `:::card[Label]{#name flags}`. */
interface Occurrence {
	readonly message: number;
	/** How many times the learner had spoken before the message it is in. */
	readonly turn: number;
	readonly start: number;
	readonly end: number;
	readonly source: string;
	readonly label?: string | undefined;
	readonly empty: boolean;
	readonly flags: Flags;
}

interface Flags {
	readonly pin: boolean;
	readonly unpin: boolean;
	readonly fold: boolean;
	readonly remove: boolean;
}

/** Replace [start, end) of a message's text with `text`. */
interface Edit {
	readonly message: number;
	readonly start: number;
	readonly end: number;
	readonly text: string;
}

const parser = unified().use(remarkParse).use(remarkDirective);

/** Every appearance of each named block, by name, in the order the names first appear. */
function namedBlocks(
	messages: readonly TutorTextIn[],
): Map<string, Occurrence[]> {
	const byName = new Map<string, Occurrence[]>();
	messages.forEach(({ text, turn }, message) => {
		for (const node of (parser.parse(text) as Root).children) {
			const id =
				node.type === "containerDirective" ? node.attributes?.id : undefined;
			const occurrence =
				node.type === "containerDirective" && id
					? occurrenceOf(node, text, { message, turn })
					: undefined;
			if (!(id && occurrence)) {
				continue;
			}
			const occurrences = byName.get(id) ?? [];
			occurrences.push(occurrence);
			byName.set(id, occurrences);
		}
	});
	return byName;
}

/** How each appearance of one block is rewritten: the newest version in one spot, the others quiet or gone. */
function blockEdits(
	occurrences: readonly Occurrence[],
	newest: Occurrence,
	flags: { pin: boolean; fold: boolean; remove: boolean },
): Edit[] {
	// The first appearance is the newest one when it is the only one.
	const [first = newest] = occurrences;
	const gone = flags.pin || flags.remove;
	const inPlace = shownInPlace(newest, flags);
	const at = (occurrence: Occurrence, text: string): Edit => ({
		message: occurrence.message,
		start: occurrence.start,
		end: occurrence.end,
		text,
	});
	// A block rewritten after the learner spoke comes forward to its newest spot.
	const forward = !gone && first.turn < newest.turn;
	if (forward) {
		return occurrences.map((occurrence) =>
			at(occurrence, occurrence === newest ? inPlace : ""),
		);
	}
	return occurrences.map((occurrence, index) => {
		if (index === 0) {
			return at(occurrence, inPlace);
		}
		const note =
			occurrence.empty || gone
				? ""
				: `:soft[Updated above: ${occurrence.label ?? newest.label ?? "an earlier note"}]`;
		return at(occurrence, note);
	});
}

/** What a block shows where it stays: nothing when pinned or removed, its newest version, maybe folded. */
function shownInPlace(
	newest: Occurrence,
	flags: { pin: boolean; fold: boolean; remove: boolean },
): string {
	if (flags.pin || flags.remove) {
		return "";
	}
	return flags.fold
		? foldUnder(newest.label ?? "Earlier", newest.source)
		: newest.source;
}

/** Applies a message's edits from the end, so the offsets of the others hold. */
function applyEdits(text: string, edits: Edit[]): string {
	let out = text;
	for (const edit of edits.sort((a, b) => b.start - a.start)) {
		out = out.slice(0, edit.start) + edit.text + out.slice(edit.end);
	}
	return out;
}

type ContainerDirective = Extract<RootContent, { type: "containerDirective" }>;

/** The appearance of a block, or undefined when the parser gave it no place in the text to rewrite. */
function occurrenceOf(
	node: ContainerDirective,
	text: string,
	{ message, turn }: { message: number; turn: number },
): Occurrence | undefined {
	const start = node.position?.start.offset;
	const end = node.position?.end.offset;
	if (start === undefined || end === undefined) {
		return undefined;
	}
	const [first] = node.children;
	const labelled =
		first?.type === "paragraph" &&
		first.data !== undefined &&
		"directiveLabel" in first.data;
	const label = labelled
		? first.children
				.map((child) => ("value" in child ? child.value : ""))
				.join("")
		: undefined;
	const has = (flag: string) =>
		node.attributes !== null &&
		node.attributes !== undefined &&
		flag in node.attributes;
	return {
		message,
		turn,
		start,
		end,
		source: text.slice(start, end),
		label: label || undefined,
		empty: node.children.length === (labelled ? 1 : 0),
		flags: {
			pin: has("pin"),
			unpin: has("unpin"),
			fold: has("fold"),
			remove: has("remove"),
		},
	};
}

/**
 * Where a block ends up after all its appearances. A pin sticks through updates until `unpin`,
 * because a tutor updating a pinned card rarely repeats the pin. New content unfolds and brings a
 * removed block back, because new content is meant to be seen.
 */
function stateAfter(occurrences: readonly Occurrence[]): {
	pin: boolean;
	fold: boolean;
	remove: boolean;
} {
	const state = { pin: false, fold: false, remove: false };
	for (const { empty, flags } of occurrences) {
		if (!empty) {
			state.fold = false;
			state.remove = false;
		}
		if (flags.pin) {
			state.pin = true;
		}
		if (flags.unpin) {
			state.pin = false;
		}
		if (flags.fold) {
			state.fold = true;
		}
		if (flags.remove) {
			state.remove = true;
		}
	}
	return state;
}

/** Wraps `source` in a fold, with a fence longer than any fence inside it. */
function foldUnder(label: string, source: string): string {
	const longest = Math.max(
		2,
		...[...source.matchAll(/^ *(:{3,})/gm)].map((m) => m[1]?.length ?? 0),
	);
	const fence = ":".repeat(longest + 1);
	return `${fence}more[${label.replace(/[[\]]/g, "")}]\n${source}\n${fence}`;
}

/** A tutor message's text, as the tutor wrote it. */
export interface TutorTextIn {
	readonly id: string;
	readonly text: string;
	/** How many times the learner had spoken before this message. */
	readonly turn: number;
}

export interface ChatLayout {
	/** Each message's text as it should render now, by message id. */
	readonly texts: ReadonlyMap<string, string>;
	/** Pinned blocks, newest version, in the order they were first written. */
	readonly pinned: readonly PinnedBlock[];
}

/** A block the tutor pinned to the top, by the name it gave it. */
export interface PinnedBlock {
	readonly name: string;
	readonly text: string;
}

/**
 * Lets the tutor manage the whole chat, not only the reply it is writing. A block it names,
 * `:::card[Up next]{#next}`, can be written again later: the newest version then shows where the
 * block first appeared and the later spot says so quietly. When the learner spoke between the
 * first spot and the newest version, the block moves to where it was written last instead, and
 * stays there, so it is near the talk it belongs to and its buttons stay live. Flags change it: `pin` moves it to the
 * top (until `unpin`), `fold` folds it away under its label, `remove` takes it out. An empty block
 * with flags changes the earlier one without new content. Everything else is left as
 * written. A pure function of the messages, so every screen lays the chat out the same way.
 */
export function layoutChat(messages: readonly TutorTextIn[]): ChatLayout {
	const edits = new Map<number, Edit[]>();
	const pinned: PinnedBlock[] = [];
	for (const [name, occurrences] of namedBlocks(messages)) {
		const newest = occurrences.findLast((o) => !o.empty);
		if (!newest) {
			continue;
		}
		const flags = stateAfter(occurrences);
		if (flags.pin && !flags.remove) {
			pinned.push({ name, text: newest.source });
		}
		for (const edit of blockEdits(occurrences, newest, flags)) {
			edits.set(edit.message, [...(edits.get(edit.message) ?? []), edit]);
		}
	}

	const texts = new Map<string, string>();
	messages.forEach(({ id, text }, message) => {
		texts.set(id, applyEdits(text, edits.get(message) ?? []));
	});
	return { texts, pinned };
}
