import { useState } from "react";
import type { CodeResult, TutorCodePart } from "@flawlezz/protocol";
import { CodeEditor } from "./CodeEditor.tsx";

/** How the run went, in a few words: its time, its exit code, or why it did not finish. */
function statusOf(result: CodeResult): string {
	if (!result.ok) {
		return "couldn't run";
	}
	if (result.timedOut) {
		return "too long";
	}
	if (result.exit !== 0) {
		return `exit ${result.exit}`;
	}
	return `${Math.max(0.1, result.millis / 1000).toFixed(1)} s`;
}

/** Code the tutor ran for itself: a small card that opens to the code and what came out. */
export function TutorCodeCard({ part }: { part: TutorCodePart }) {
	const [open, setOpen] = useState(false);
	const { result } = part;
	const status = statusOf(result);
	const failed = !result.ok || result.timedOut || result.exit !== 0;
	return (
		<div className="tutor-code" data-open={open || undefined}>
			<button
				type="button"
				className="tutor-code-chip"
				aria-expanded={open}
				onClick={() => setOpen((was) => !was)}
			>
				<svg viewBox="0 0 20 20" aria-hidden={true}>
					<path d="M7 5L2 10l5 5M13 5l5 5-5 5" />
				</svg>
				Worked it out in {part.language}
				<span className="tutor-code-status" data-failed={failed || undefined}>
					{status}
				</span>
				<svg
					className="tutor-code-caret"
					viewBox="0 0 12 12"
					aria-hidden={true}
				>
					<path d="M3 4.5l3 3 3-3" />
				</svg>
			</button>
			{open ? (
				<div className="tutor-code-body">
					{Object.entries(part.files).map(([path, contents]) => (
						<div key={path} className="tutor-code-file">
							<span className="tutor-code-path">{path}</span>
							<div className="tutor-code-editor">
								<CodeEditor
									filename={path}
									value={contents}
									readOnly={true}
									label={`${path}, code the tutor ran`}
								/>
							</div>
						</div>
					))}
					{result.ok ? (
						(result.stdout !== "" || result.stderr !== "") && (
							<pre className="workspace-output tutor-code-output">
								{result.stdout}
								{result.stderr !== "" && (
									<span className="workspace-stderr">{result.stderr}</span>
								)}
								{result.truncated ? (
									<span className="workspace-cut">… cut off here</span>
								) : null}
							</pre>
						)
					) : (
						<p className="tutor-code-error">{result.error}</p>
					)}
				</div>
			) : null}
		</div>
	);
}
