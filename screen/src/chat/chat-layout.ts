import type { Root, RootContent } from "mdast";
import remarkDirective from "remark-directive";
import remarkParse from "remark-parse";
import { unified } from "unified";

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
	readonly pinned: readonly string[];
}

/** One appearance of a named block: `:::card[Label]{#name flags}`. */
interface Occurrence {
	readonly message: number;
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

const parser = unified().use(remarkParse).use(remarkDirective);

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
	const byName = new Map<string, Occurrence[]>();
	messages.forEach(({ text }, message) => {
		for (const node of (parser.parse(text) as Root).children) {
			const id =
				node.type === "containerDirective" ? node.attributes?.id : undefined;
			if (
				node.type !== "containerDirective" ||
				!id ||
				node.position?.start.offset === undefined ||
				node.position.end.offset === undefined
			)
				continue;
			const occurrences = byName.get(id) ?? [];
			occurrences.push(occurrenceOf(node, text, message));
			byName.set(id, occurrences);
		}
	});

	// Edits per message: replace [start, end) with text. Applied from the end so offsets hold.
	const edits = messages.map(
		() => [] as { start: number; end: number; text: string }[],
	);
	const pinned: string[] = [];
	for (const occurrences of byName.values()) {
		const [first] = occurrences;
		const newest = occurrences.findLast((o) => !o.empty);
		if (!first || !newest) continue;
		const flags = stateAfter(occurrences);

		let inPlace = newest.source;
		if (flags.remove) inPlace = "";
		else if (flags.pin) {
			pinned.push(newest.source);
			inPlace = "";
		} else if (flags.fold)
			inPlace = foldUnder(newest.label ?? "Earlier", newest.source);
		// A block rewritten after the learner spoke comes forward to its newest spot.
		const forward =
			!flags.pin &&
			!flags.remove &&
			!newest.empty &&
			messages[first.message]!.turn < messages[newest.message]!.turn;
		if (forward) {
			for (const occurrence of occurrences)
				edits[occurrence.message]!.push({
					start: occurrence.start,
					end: occurrence.end,
					text: occurrence === newest ? inPlace : "",
				});
			continue;
		}
		edits[first.message]!.push({
			start: first.start,
			end: first.end,
			text: inPlace,
		});

		for (const later of occurrences.slice(1)) {
			const note =
				!later.empty && !flags.pin && !flags.remove
					? `:soft[Updated above: ${later.label ?? newest.label ?? "an earlier note"}]`
					: "";
			edits[later.message]!.push({
				start: later.start,
				end: later.end,
				text: note,
			});
		}
	}

	const texts = new Map<string, string>();
	messages.forEach(({ id, text }, message) => {
		let out = text;
		for (const edit of edits[message]!.sort((a, b) => b.start - a.start))
			out = out.slice(0, edit.start) + edit.text + out.slice(edit.end);
		texts.set(id, out);
	});
	return { texts, pinned };
}

type ContainerDirective = Extract<RootContent, { type: "containerDirective" }>;

function occurrenceOf(
	node: ContainerDirective,
	text: string,
	message: number,
): Occurrence {
	const start = node.position!.start.offset!;
	const end = node.position!.end.offset!;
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
		if (!empty) state.fold = state.remove = false;
		if (flags.pin) state.pin = true;
		if (flags.unpin) state.pin = false;
		if (flags.fold) state.fold = true;
		if (flags.remove) state.remove = true;
	}
	return state;
}

/** Wraps `source` in a fold, with a fence longer than any fence inside it. */
function foldUnder(label: string, source: string): string {
	const longest = Math.max(
		2,
		...[...source.matchAll(/^ *(:{3,})/gm)].map((m) => m[1]!.length),
	);
	const fence = ":".repeat(longest + 1);
	return `${fence}more[${label.replace(/[[\]]/g, "")}]\n${source}\n${fence}`;
}
