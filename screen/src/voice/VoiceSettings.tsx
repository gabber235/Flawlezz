import { useCallback, useEffect, useState } from "react";
import { EngineRow, type SettingsLayout } from "../connect/SearchSettings.tsx";
import { radioKeys } from "../settings/radio.ts";
import {
	voiceShell,
	voiceProblem,
	type Recognizer,
	type VoiceShell,
} from "./shell.ts";
import "../connect/search.css";
import "./voice.css";

/**
 * One quiet line naming the recognizer in use, which opens into the list, like web search.
 * One that needs a model offers the download, then is picked once it is ready.
 */
function RecognizerChoice({
	shell,
	layout,
}: {
	shell: VoiceShell;
	layout: SettingsLayout;
}) {
	const [recognizers, setRecognizers] = useState<readonly Recognizer[]>();
	const [opened, setOpen] = useState(false);
	const open = layout === "page" || opened;
	const [downloads, setDownloads] = useState<ReadonlyMap<string, number>>(
		new Map(),
	);
	const [problem, setProblem] = useState<string>();
	const refresh = useCallback(
		() =>
			shell
				.recognizers()
				.then(setRecognizers, (error: unknown) =>
					setProblem(voiceProblem(error)),
				),
		[shell],
	);

	useEffect(() => {
		refresh();
		return shell.listen((event) => {
			if (event.type === "download") {
				setDownloads((current) =>
					current.has(event.id)
						? new Map(current).set(event.id, event.doneMb / event.totalMb)
						: current,
				);
			}
		});
	}, [shell, refresh]);

	if (!recognizers) {
		return null;
	}
	const using = recognizers.find((r) => r.chosen);

	async function choose(id: string) {
		setProblem(undefined);
		setRecognizers((current) =>
			current?.map((r) => ({ ...r, chosen: r.id === id })),
		);
		await shell
			.choose(id)
			.catch((error: unknown) => setProblem(voiceProblem(error)));
		await refresh();
	}

	async function download(id: string) {
		setProblem(undefined);
		setDownloads((current) => new Map(current).set(id, 0));
		try {
			await shell.download(id);
			await choose(id);
		} catch (error) {
			setProblem(voiceProblem(error));
		} finally {
			setDownloads((current) => {
				const next = new Map(current);
				next.delete(id);
				return next;
			});
		}
	}

	return (
		<div className="search-settings voice-settings">
			{layout === "summary" && (
				<div className="search-summary">
					<p className="search-title">Voice</p>
					<button
						className="text-button search-change"
						type="button"
						aria-expanded={open}
						onClick={() => setOpen(!open)}
					>
						{open ? "Done" : "Change"}
					</button>
				</div>
			)}
			{!open && (
				<p className="search-using">
					{using ? (
						<>
							Listening with <strong>{using.name}</strong>
							{!using.ready && (
								<span className="search-soft"> (needs a download)</span>
							)}
						</>
					) : (
						<span className="search-soft">
							Pick how to turn your voice into words.
						</span>
					)}
				</p>
			)}
			{open ? (
				<div
					className="search-engines"
					role="radiogroup"
					aria-label="Voice"
					onKeyDown={radioKeys}
				>
					{recognizers.map((recognizer) => {
						const progress = downloads.get(recognizer.id);
						// The size to download, for one that is here but not ready yet.
						const downloadMb =
							recognizer.available && !recognizer.ready
								? recognizer.downloadMb
								: undefined;
						return (
							<div key={recognizer.id}>
								<EngineRow
									name={recognizer.name}
									note={
										recognizer.available
											? `${recognizer.note} Understands ${recognizer.languages}.`
											: `Not on this computer. ${recognizer.note}`
									}
									chosen={recognizer.chosen}
									onChoose={
										recognizer.available && recognizer.ready
											? () => choose(recognizer.id)
											: undefined
									}
									action={
										downloadMb !== undefined &&
										progress === undefined && (
											<button
												className="text-button search-action"
												type="button"
												onClick={() => download(recognizer.id)}
											>
												Download {formatSize(downloadMb)}
											</button>
										)
									}
								/>
								{progress !== undefined && (
									<div
										className="voice-progress"
										role="progressbar"
										aria-label={`Downloading ${recognizer.name}`}
										aria-valuenow={Math.round(progress * 100)}
									>
										<div
											className="voice-progress-fill"
											style={{ width: `${progress * 100}%` }}
										/>
									</div>
								)}
							</div>
						);
					})}
				</div>
			) : null}
			{problem ? (
				<p className="search-problem" role="alert">
					{problem}
				</p>
			) : null}
		</div>
	);
}

const formatSize = (mb: number) =>
	mb >= 1000 ? `${(mb / 1000).toFixed(1)} GB` : `${Math.round(mb)} MB`;

/** Which recognizer turns the learner's voice into words, when this page has voice at all. */
export function VoiceSettings({
	layout = "summary",
}: {
	layout?: SettingsLayout;
}) {
	return voiceShell ? (
		<RecognizerChoice shell={voiceShell} layout={layout} />
	) : null;
}
