import { useEffect, useRef, useState } from "react";
import type { Running, Workspace } from "@flawlezz/protocol";
import { Burst } from "../juice/Burst.tsx";
import { juice } from "../juice/juice.ts";
import { CodeEditor } from "./CodeEditor.tsx";
import { readDraft, saveDraft } from "./drafts.ts";
import { outcome, type Run } from "./workspace.ts";
import "./workspace.css";

interface WorkspaceViewProps {
	readonly workspace: Workspace;
	/** Where unsent edits are kept on this device, so a reload or a closed pane keeps them. */
	readonly draftKey: string;
	/** This workspace's runs, oldest first. */
	readonly runs: readonly Run[];
	readonly running?: Running | undefined;
	/** Starts a run; false when the engine refused it (the reason shows in the chat). */
	readonly onRun?:
		| ((
				mode: "run" | "check",
				files: Readonly<Record<string, string>>,
		  ) => Promise<boolean>)
		| undefined;
	/** The tutor is replying: Check waits, since it asks for a reply. */
	readonly replying: boolean;
	/** An earlier chat: the code as it was, nothing to run. */
	readonly readOnly?: boolean;
}

/** After this long a run is probably downloading its language for the first time, so the wait gets explained. */
const slowMs = 2500;

/** What came out: the run going on, the latest result, or what to do first. */
function RunState({
	running,
	slow,
	language,
	latest,
	celebrate,
	readOnly,
	checks,
}: {
	running: Running | undefined;
	slow: boolean;
	language: string;
	latest: Run | undefined;
	celebrate: boolean;
	readOnly: boolean;
	checks: boolean;
}) {
	if (running) {
		return (
			<p className="workspace-running">
				<span className="typing" aria-hidden={true}>
					<i />
					<i />
					<i />
				</span>
				{running.mode === "check" ? "Checking" : "Running"}
				{slow ? (
					<small>
						The first run of {language} downloads it, which can take a minute.
					</small>
				) : null}
			</p>
		);
	}
	if (latest) {
		return <Result key={latest.id} run={latest} celebrate={celebrate} />;
	}
	return <p className="workspace-empty">{emptyText(readOnly, checks)}</p>;
}

/** What to do first, before anything has run. */
function emptyText(readOnly: boolean, checks: boolean): string {
	if (readOnly) {
		return "Not run.";
	}
	return checks
		? "Run it to try, Check when it's ready."
		: "Run it to see what it does.";
}

function Result({ run, celebrate }: { run: Run; celebrate: boolean }) {
	const { tone, headline } = outcome(run.part);
	const { result } = run.part;
	return (
		<div className="workspace-outcome" data-tone={tone}>
			<p className="workspace-headline">
				{celebrate ? <Burst size="medium" /> : null}
				{tone === "pass" && (
					<svg viewBox="0 0 16 16" aria-hidden={true}>
						<path d="M3.5 8.5l3 3 6-7" />
					</svg>
				)}
				{headline}
			</p>
			{result.ok && (result.stdout !== "" || result.stderr !== "") && (
				<pre className="workspace-output">
					{result.stdout}
					{result.stderr !== "" && (
						<span className="workspace-stderr">{result.stderr}</span>
					)}
					{result.truncated ? (
						<span className="workspace-cut">… cut off here</span>
					) : null}
				</pre>
			)}
		</div>
	);
}

/** True once `active` has lasted `slowMs`. */
function useSlow(active: boolean): boolean {
	const [slow, setSlow] = useState(false);
	useEffect(() => {
		setSlow(false);
		if (!active) {
			return;
		}
		const timer = setTimeout(() => setSlow(true), slowMs);
		return () => clearTimeout(timer);
	}, [active]);
	return slow;
}

/** A passing check that lands while the learner watches celebrates once; one read back from before does not. */
function useCelebrate(latest: Run | undefined): boolean {
	const seen = useRef(latest?.id);
	const [celebrating, setCelebrating] = useState<Run["id"]>();
	useEffect(() => {
		if (!latest || latest.id === seen.current) {
			return;
		}
		seen.current = latest.id;
		if (outcome(latest.part).tone === "pass") {
			setCelebrating(latest.id);
			juice.fire("medium");
		}
	}, [latest]);
	return (
		celebrating !== undefined &&
		celebrating === latest?.id &&
		juice.size("medium") === "medium"
	);
}

/** An unsent draft first, then the files of the last run, then the tutor's starting files; only the workspace's own paths. */
function startingFiles(
	workspace: Workspace,
	runs: readonly Run[],
	draftKey: string,
): Record<string, string> {
	const draft = readDraft(draftKey, isFiles);
	const ran = runs.at(-1)?.part.files;
	return Object.fromEntries(
		Object.entries(workspace.files).map(([path, start]) => [
			path,
			draft?.[path] ?? ran?.[path] ?? start,
		]),
	);
}

const isFiles = (saved: unknown): saved is Record<string, string> =>
	saved !== null &&
	typeof saved === "object" &&
	Object.values(saved).every((v) => typeof v === "string");

/** The Workspace: the learner's files in an editor, the tutor's check beside them read only, Run and Check, and what came out. */
export function WorkspaceView({
	workspace,
	draftKey,
	runs,
	running,
	onRun,
	replying,
	readOnly = false,
}: WorkspaceViewProps) {
	const [files, setFiles] = useState(() =>
		startingFiles(workspace, runs, draftKey),
	);
	const paths = Object.keys(workspace.files);
	const checkPaths = Object.keys(workspace.check?.files ?? {});
	// A workspace comes with at least one file; without one there is nothing to open.
	const [open, setOpen] = useState(paths[0] ?? "");
	const latest = runs.at(-1);
	const slow = useSlow(running !== undefined);
	const celebrate = useCelebrate(latest);

	const edit = (path: string, contents: string) => {
		setFiles((current) => {
			const next = { ...current, [path]: contents };
			saveDraft(draftKey, next);
			return next;
		});
	};
	const canRun = !readOnly && onRun !== undefined && running === undefined;
	const run = (mode: "run" | "check") => {
		if (canRun && (mode === "run" || !replying)) {
			onRun(mode, files);
		}
	};

	const openCheck = checkPaths.includes(open);
	return (
		<div className="workspace">
			<div className="workspace-tabs" role="tablist" aria-label="Files">
				<span className="workspace-language">{workspace.language}</span>
				{[...paths, ...checkPaths].map((path) => (
					<button
						key={path}
						type="button"
						role="tab"
						className="workspace-tab"
						aria-selected={open === path}
						data-check={checkPaths.includes(path) || undefined}
						onClick={() => setOpen(path)}
					>
						{path}
						{checkPaths.includes(path) && (
							<span className="workspace-tab-note">check</span>
						)}
					</button>
				))}
			</div>
			<div className="workspace-editor">
				<CodeEditor
					key={open}
					filename={open}
					label={openCheck ? `${open}, the tutor's check, read only` : open}
					value={(openCheck ? workspace.check?.files[open] : files[open]) ?? ""}
					readOnly={readOnly || openCheck}
					onChange={(contents) => edit(open, contents)}
					onRun={() => run("run")}
				/>
			</div>
			{!readOnly && (
				<div className="workspace-actions">
					<button
						type="button"
						className="press-button press-quiet workspace-run"
						disabled={!canRun}
						onClick={() => run("run")}
						title="Run (Cmd Enter)"
					>
						<svg viewBox="0 0 12 12" aria-hidden={true}>
							<path d="M3 2l7 4-7 4z" />
						</svg>
						Run
					</button>
					{workspace.check !== undefined && (
						<button
							type="button"
							className="press-button workspace-check"
							disabled={!canRun || replying}
							onClick={() => run("check")}
						>
							Check
						</button>
					)}
				</div>
			)}
			<div className="workspace-result" aria-live="polite">
				<RunState
					running={running}
					slow={slow}
					language={workspace.language}
					latest={latest}
					celebrate={celebrate}
					readOnly={readOnly}
					checks={workspace.check !== undefined}
				/>
			</div>
		</div>
	);
}
