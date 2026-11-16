import type { CodeSetup } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { device } from "../phone/link.ts";
import { Switch } from "./Switch.tsx";
import { ConfirmButton } from "./ConfirmButton.tsx";

/** What separates an image's name from its tag or digest. */
const tagMark = /[:@]/;

/** The version a tag starts with, as in `3.13` of `3.13-slim`. */
const leadingVersion = /^\d+(\.\d+)*/;

const sizeUnit = / (MB|GB)$/;

/** `python:3.13-slim` reads as python 3.13; a registry path keeps only its last part. */
function languageName(image: string): string {
	const last = image.split("/").at(-1) ?? image;
	const [name = image, tag] = last.split(tagMark);
	const version = tag?.match(leadingVersion)?.[0];
	return version ? `${name} ${version}` : name;
}

function megabytes(bytes: number, unit = true): string {
	const mb = bytes / 1_000_000;
	const text =
		mb >= 1000
			? `${(mb / 1000).toFixed(1)} GB`
			: `${mb < 10 ? mb.toFixed(1) : Math.round(mb)} MB`;
	return unit ? text : text.replace(sizeUnit, "");
}

/** Running code: turn it on (a download), watch it get ready, see and clear the languages it keeps. */
export function CodeSettings({
	client,
	code,
}: {
	client: EngineClient;
	code: CodeSetup;
}) {
	const where = device === "phone" ? "your Mac" : "this Mac";
	const send = (
		type: "turn-on-code" | "turn-off-code" | "clear-code-languages",
	) => client.send({ type });

	if (code.status === "unavailable") {
		return (
			<div className="settings-group">
				<p className="settings-lead">
					Code can't run on {where}: {code.reason}.
				</p>
			</div>
		);
	}

	return (
		<>
			<div className="settings-group">
				<div className="settings-row">
					<div className="settings-row-text">
						<p className="settings-row-title">Run code on {where}</p>
						<p className="settings-row-note">
							The tutor can open workspaces for you to write and run code, and
							run code itself to work things out.
						</p>
					</div>
					<Switch
						on={code.status !== "off"}
						label={`Run code on ${where}`}
						onChange={(on) => send(on ? "turn-on-code" : "turn-off-code")}
					/>
				</div>
				{code.status === "off" && code.downloadBytes > 0 && (
					<p className="settings-row-note settings-fine">
						Turning it on downloads {megabytes(code.downloadBytes)}.
					</p>
				)}
				{code.status === "off" && code.problem && (
					<p className="settings-problem" role="alert">
						{code.problem}
					</p>
				)}
				{code.status === "downloading" && (
					<div className="settings-progress-row">
						<div
							className="settings-progress"
							role="progressbar"
							aria-label="Getting it ready"
							aria-valuemin={0}
							aria-valuemax={code.total}
							aria-valuenow={code.done}
						>
							<div
								className="settings-progress-fill"
								style={{
									transform: `scaleX(${code.total > 0 ? code.done / code.total : 0})`,
								}}
							/>
						</div>
						<span className="settings-row-note">
							{megabytes(code.done, false)} of {megabytes(code.total)}
						</span>
						<button
							type="button"
							className="text-button"
							onClick={() => send("turn-off-code")}
						>
							Cancel
						</button>
					</div>
				)}
				{code.status === "ready" && code.builtHere && (
					<p className="settings-row-note settings-fine">
						Using the runner built in this checkout.
					</p>
				)}
			</div>

			<div className="settings-group">
				<p className="settings-group-title">How it stays safe</p>
				<ul className="settings-safety">
					<li>
						Every run gets its own small Linux computer, made fresh and thrown
						away after.
					</li>
					<li>It sees only the workspace's files. Nothing else on {where}.</li>
					<li>It has no internet.</li>
					<li>
						It gets one processor and 512 MB of memory, and stops after 20
						seconds (up to 2 minutes when the tutor runs it).
					</li>
				</ul>
			</div>

			{code.status === "ready" && (
				<div className="settings-group">
					<div className="settings-row">
						<div className="settings-row-text">
							<p className="settings-row-title">Languages</p>
							<p className="settings-row-note">
								{code.languages.length === 0
									? "Each language downloads the first time it runs."
									: "Downloaded on their first run and kept, so the next run starts at once."}
							</p>
						</div>
						{code.languages.length > 0 && (
							<ConfirmButton
								label={`Clear ${megabytes(code.languages.reduce((sum, language) => sum + language.bytes, 0))}`}
								question="Download them again next time?"
								onConfirm={() => send("clear-code-languages")}
							/>
						)}
					</div>
					{code.languages.length > 0 && (
						<ul className="settings-chips">
							{code.languages.map((language) => (
								<li key={language.image}>
									<span className="settings-chip-name">
										{languageName(language.image)}
									</span>
									<span className="settings-chip-size">
										{megabytes(language.bytes)}
									</span>
								</li>
							))}
						</ul>
					)}
				</div>
			)}
		</>
	);
}

/** One line for the settings rail. */
export function codeStatus(code: CodeSetup): string {
	switch (code.status) {
		case "unavailable":
			return "Not on this computer";
		case "off":
			return "Off";
		case "downloading":
			return `Getting ready, ${Math.round((code.done / Math.max(1, code.total)) * 100)}%`;
		case "ready":
			return code.languages.length === 0
				? "On"
				: `On, ${code.languages.length} ${code.languages.length === 1 ? "language" : "languages"}`;
	}
}
