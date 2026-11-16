// biome-ignore-all lint/style/useFilenamingConvention: component modules are named in PascalCase after what they show; this one holds the material chip and the reading card
import type { Library, Material, MaterialId, Unit } from "@flawlezz/protocol";
import "./material.css";

/** How many of the newest ideas a reading card names; the rest are counted. */
const ideasNamed = 5;

interface ReadingCardProps {
	readonly id: MaterialId;
	readonly library: Library;
	readonly onRetry: (id: MaterialId) => void;
}

/** The newest ideas as chips that pop in as they are found; older ones are counted. */
function FoundIdeas({ ideas }: { ideas: readonly Unit[] }) {
	const newest = ideas.slice(-ideasNamed);
	const more = ideas.length - newest.length;
	return (
		<div className="reading-ideas">
			<span className="reading-ideas-label">Found so far</span>
			<div className="reading-chips">
				{more > 0 && <span className="reading-more">+{more}</span>}
				{newest.map((unit) => (
					<span key={unit.id} className="reading-chip" title={unit.summary}>
						{unit.title}
					</span>
				))}
			</div>
		</div>
	);
}

function waitingLine(library: Library, id: MaterialId): string {
	const ahead = library.materials.findIndex((m) => m.id === id);
	const reading = library.materials
		.slice(0, ahead)
		.some(
			(m) => m.reading.status === "reading" || m.reading.status === "waiting",
		);
	return reading
		? "Next, after the one before it"
		: "Starts as soon as a model is connected";
}

const glyphText: Record<Material["kind"], string> = {
	pdf: "PDF",
	image: "IMG",
	text: "TXT",
};

/** What the tutor is doing with material that is not read yet. */
const readingKick: Record<
	Exclude<Material["reading"]["status"], "read">,
	string
> = {
	stopped: "Reading paused",
	waiting: "Up to read",
	reading: "Reading",
};

function FileGlyph({ kind }: { kind: Material["kind"] }) {
	return (
		<span className="file-glyph" data-kind={kind} aria-hidden={true}>
			{glyphText[kind]}
		</span>
	);
}

const count = (n: number, word: string) => `${n} ${word}${n === 1 ? "" : "s"}`;

const money = (dollars: number) =>
	dollars < 0.01 ? "under $0.01" : `$${dollars.toFixed(2)}`;

/** A material once read: one quiet line that opens to the ideas found, by region. */
function ReadDone({
	material,
	ideas,
	library,
}: {
	material: Material;
	ideas: readonly Unit[];
	library: Library;
}) {
	const regionNames = new Map(
		library.regions.map((region) => [region.id, region.name]),
	);
	const regions = Map.groupBy(
		ideas,
		(unit) => regionNames.get(unit.region) ?? "",
	);
	return (
		<details className="reading-done">
			<summary>
				<span className="reading-check" aria-hidden={true} />
				<span>
					Read <strong>{material.name}</strong>: {count(ideas.length, "idea")}
					{regions.size > 1 ? ` in ${regions.size} regions` : ""}
				</span>
				{material.cost > 0 && (
					<span className="reading-cost">{money(material.cost)}</span>
				)}
			</summary>
			<div className="reading-regions">
				{[...regions].map(([region, units]) => (
					<div key={region} className="reading-region">
						<span className="reading-ideas-label">{region}</span>
						<div className="reading-chips">
							{units.map((unit) => (
								<span
									key={unit.id}
									className="reading-chip"
									title={unit.summary}
								>
									{unit.title}
								</span>
							))}
						</div>
					</div>
				))}
			</div>
		</details>
	);
}

/** The file the learner added, on their side of the chat. */
export function MaterialChip({
	name,
	material,
}: {
	name: string;
	material?: Material | undefined;
}) {
	return (
		<div className="material-chip">
			<FileGlyph kind={material?.kind ?? "text"} />
			<span className="material-chip-name">{name}</span>
			{material !== undefined && (
				<span className="material-chip-extent">{material.extent}</span>
			)}
		</div>
	);
}

/**
 * The tutor reading a piece of material, live: where it is, how far, and the ideas it finds
 * as they land on the map. Once read it settles into one quiet line.
 */
export function ReadingCard({ id, library, onRetry }: ReadingCardProps) {
	const material = library.materials.find((m) => m.id === id);
	if (!material) {
		return <p className="reading-gone">This material was removed.</p>;
	}
	const ideas = library.units.filter((unit) =>
		unit.from.some((source) => source.material === id),
	);
	const { reading } = material;

	if (reading.status === "read") {
		return <ReadDone material={material} ideas={ideas} library={library} />;
	}

	const done =
		reading.status === "reading" || reading.status === "stopped"
			? reading.done
			: 0;
	const total =
		reading.status === "reading" || reading.status === "stopped"
			? reading.total
			: 0;
	const share = total > 0 ? Math.max(done / total, 0.04) : 0;
	return (
		<div className="reading" data-status={reading.status} role="status">
			<div className="reading-head">
				<span className="reading-kick">{readingKick[reading.status]}</span>
				<span className="reading-name">{material.name}</span>
			</div>
			{reading.status === "stopped" ? (
				<div className="reading-problem">
					<p>{reading.problem}</p>
					<button
						className="press-button press-quiet"
						type="button"
						onClick={() => onRetry(id)}
					>
						Try again
					</button>
				</div>
			) : (
				<>
					<div className="reading-where">
						{reading.status === "reading"
							? reading.at
							: waitingLine(library, id)}
					</div>
					<div className="reading-bar" aria-hidden={true}>
						<div
							className="reading-bar-fill"
							data-moving={reading.status === "reading" || undefined}
							style={{ width: `${share * 100}%` }}
						/>
					</div>
				</>
			)}
			{ideas.length > 0 && <FoundIdeas ideas={ideas} />}
		</div>
	);
}
