import {
	useEffect,
	useId,
	useMemo,
	useRef,
	useState,
	type SubmitEvent,
} from "react";
import type {
	AiConnection,
	Command,
	ProviderOption,
	SearchSetup,
	SignInAsk,
	SignInMethod,
} from "@flawlezz/protocol";
import { TypingDots } from "../controls.tsx";
import type { EngineClient, SendFailure } from "../engine/client.ts";
import { openInBrowser } from "../platform.ts";
import { connectStage, type SignInStep } from "./connect-stage.ts";
import { SearchSettings } from "./SearchSettings.tsx";
import { VoiceSettings } from "../voice/VoiceSettings.tsx";
import { PhoneSettings } from "../phone/PhoneSettings.tsx";
import "./connect.css";

/** What separates the words of a search. */
const whitespace = /\s+/;

interface ConnectProps {
	readonly client: EngineClient;
	readonly providers: readonly ProviderOption[];
	readonly ai: AiConnection;
	readonly search: SearchSetup;
}

/** The provider offered first, as one click: it reaches the most models with one account. */
const featured = "openrouter";

type Send = (command: Command) => Promise<boolean>;

interface ProviderSignInProps {
	readonly client: EngineClient;
	/** The providers that can be added; ones already connected are left out by the caller. */
	readonly providers: readonly ProviderOption[];
	readonly ai: AiConnection;
	/** `featured`: OpenRouter first, as one click, for a first connection. `list`: the searchable list straight away. */
	readonly start: "featured" | "list";
}

function Choose({
	providers,
	problem,
	onSignIn,
}: {
	providers: readonly ProviderOption[];
	problem?: string | undefined;
	onSignIn: (provider: string, method: SignInMethod) => void;
}) {
	const [others, setOthers] = useState(false);
	const hasFeatured = providers.some((p) => p.id === featured);

	return (
		<div className="connect-body">
			{problem ? (
				<p className="connect-problem" role="alert">
					{problem}
				</p>
			) : null}
			{hasFeatured && (
				<>
					<button
						type="button"
						className="press-button connect-main"
						onClick={() => onSignIn(featured, "account")}
					>
						Connect with OpenRouter
					</button>
					<p className="connect-hint">
						One account for models from every big AI lab. Opens OpenRouter in
						your browser; sign in or make an account, then come back here.
					</p>
					<button
						type="button"
						className="text-button"
						onClick={() => onSignIn(featured, "key")}
					>
						I already have an OpenRouter key
					</button>
				</>
			)}
			<div className="connect-divider" />
			{others ? (
				<ProviderList
					providers={providers.filter((p) => p.id !== featured)}
					onSignIn={onSignIn}
				/>
			) : (
				<button
					type="button"
					className="press-button press-quiet connect-others"
					onClick={() => setOthers(true)}
				>
					Use ChatGPT, Claude, Gemini or another provider
				</button>
			)}
		</div>
	);
}

function ProviderList({
	providers,
	onSignIn,
}: {
	providers: readonly ProviderOption[];
	onSignIn: (provider: string, method: SignInMethod) => void;
}) {
	const [query, setQuery] = useState("");
	const [open, setOpen] = useState<string>();
	const shown = useMemo(() => {
		const words = query.toLowerCase().split(whitespace).filter(Boolean);
		return providers.filter((p) =>
			words.every((w) =>
				`${p.name} ${p.id} ${p.signIn.map((o) => o.label).join(" ")}`
					.toLowerCase()
					.includes(w),
			),
		);
	}, [providers, query]);

	return (
		<div className="provider-list">
			<input
				className="field"
				value={query}
				onChange={(event) => setQuery(event.target.value)}
				placeholder="Search providers"
				aria-label="Search providers"
				// biome-ignore lint/a11y/noAutofocus: The provider list opens on the learner's request, and the search box is where they start typing.
				autoFocus={true}
			/>
			<ul className="provider-items">
				{shown.map((provider) => (
					<li
						key={provider.id}
						className="provider-item"
						data-open={open === provider.id || undefined}
					>
						<button
							type="button"
							className="provider-name"
							aria-expanded={open === provider.id}
							onClick={() =>
								setOpen(open === provider.id ? undefined : provider.id)
							}
						>
							<span>{provider.name}</span>
							{provider.signIn.some((o) => o.subscription) && (
								<span className="provider-tag">uses your plan</span>
							)}
						</button>
						{open === provider.id && (
							<div className="provider-methods">
								{provider.signIn.map((option) => (
									<button
										type="button"
										key={option.method}
										className={
											option.method === "account"
												? "press-button"
												: "press-button press-quiet"
										}
										onClick={() => onSignIn(provider.id, option.method)}
									>
										{option.method === "account" ? option.label : "Paste a key"}
									</button>
								))}
							</div>
						)}
					</li>
				))}
				{shown.length === 0 && (
					<li className="connect-hint provider-none">
						No provider matches “{query}”.
					</li>
				)}
			</ul>
		</div>
	);
}

function SigningIn({
	providerName,
	step,
	send,
}: {
	providerName: string;
	step: SignInStep;
	send: Send;
}) {
	const cancel = (
		<button
			type="button"
			className="text-button connect-cancel"
			onClick={() => send({ type: "cancel-sign-in" })}
		>
			Cancel
		</button>
	);

	switch (step.kind) {
		case "starting":
		case "checking":
			return (
				<div className="connect-body connect-waiting">
					<TypingDots
						label={step.kind === "checking" ? "Checking" : "Starting"}
					/>
					<p className="connect-hint">
						{step.kind === "checking"
							? `Checking that ${providerName} works…`
							: (step.note ?? `Connecting ${providerName}…`)}
					</p>
					{cancel}
				</div>
			);
		case "browser":
			return (
				<div className="connect-body connect-waiting">
					<TypingDots label="Waiting for the browser" />
					<p className="connect-status">Finish signing in on {providerName}</p>
					<p className="connect-hint">
						Your browser should have opened. When you approve there, this page
						moves on by itself.
					</p>
					<div className="connect-actions">
						<button
							type="button"
							className="text-button"
							onClick={() => openInBrowser(step.url)}
						>
							Open the page again
						</button>
						{cancel}
					</div>
					{step.canPaste ? <PasteFallback send={send} /> : null}
				</div>
			);
		case "device":
			return (
				<div className="connect-body connect-waiting">
					<p className="connect-status">Enter this code on {providerName}</p>
					<button
						type="button"
						className="device-code"
						title="Copy"
						onClick={() => navigator.clipboard?.writeText(step.code)}
					>
						{step.code}
					</button>
					<p className="connect-hint">
						Click the code to copy it, then open the page and paste it there.
					</p>
					<div className="connect-actions">
						<button
							type="button"
							className="press-button"
							onClick={() => openInBrowser(step.url)}
						>
							Open the page
						</button>
					</div>
					{cancel}
				</div>
			);
		case "ask":
			return (
				<Question
					key={step.ask.message}
					providerName={providerName}
					ask={step.ask}
					send={send}
					cancel={cancel}
				/>
			);
	}
}

function Question({
	providerName,
	ask,
	send,
	cancel,
}: {
	providerName: string;
	ask: SignInAsk;
	send: Send;
	cancel: React.ReactNode;
}) {
	const [value, setValue] = useState("");
	const [sending, setSending] = useState(false);
	const answerId = useId();

	// Free text may be left blank ("blank for github.com"); keys and choices may not.
	const required = ask.kind !== "text";

	async function answer(text: string) {
		if ((required && !text.trim()) || sending) {
			return;
		}
		setSending(true);
		await send({ type: "answer-sign-in", text: text.trim() });
		setSending(false);
	}

	if (ask.kind === "select") {
		return (
			<div className="connect-body">
				<p className="connect-label">{ask.message}</p>
				<div className="choice-list">
					{ask.options.map((option) => (
						<button
							type="button"
							key={option.id}
							className="choice"
							disabled={sending}
							onClick={() => answer(option.id)}
						>
							<span>{option.label}</span>
							{option.description ? (
								<span className="choice-detail">{option.description}</span>
							) : null}
						</button>
					))}
				</div>
				{cancel}
			</div>
		);
	}

	const submit = (event: SubmitEvent<HTMLFormElement>) => {
		event.preventDefault();
		answer(value);
	};
	return (
		<form className="connect-body" onSubmit={submit}>
			<label className="connect-label" htmlFor={answerId}>
				{ask.kind === "secret" ? `Your ${providerName} key` : ask.message}
			</label>
			<div className="connect-row">
				<input
					id={answerId}
					className="field"
					type={ask.kind === "secret" ? "password" : "text"}
					value={value}
					onChange={(event) => setValue(event.target.value)}
					placeholder={
						ask.placeholder ?? (ask.kind === "secret" ? "Paste it here" : "")
					}
					autoComplete="off"
					spellCheck={false}
					// biome-ignore lint/a11y/noAutofocus: The question appears after the learner chose a sign in step, and its field is where they answer.
					autoFocus={true}
				/>
				<button
					className="press-button"
					type="submit"
					disabled={(required && !value.trim()) || sending}
				>
					{ask.kind === "secret" ? "Connect" : "Next"}
				</button>
			</div>
			{ask.kind === "secret" && (
				<p className="connect-hint">It stays in your Mac's keychain.</p>
			)}
			{cancel}
		</form>
	);
}

function PasteFallback({ send }: { send: Send }) {
	const [code, setCode] = useState("");
	async function paste(event: SubmitEvent<HTMLFormElement>) {
		event.preventDefault();
		if (
			code.trim() &&
			(await send({ type: "answer-sign-in", text: code.trim() }))
		) {
			setCode("");
		}
	}
	return (
		<details className="connect-fallback">
			<summary>Browser on another device?</summary>
			<form className="connect-row" onSubmit={paste}>
				<input
					className="field"
					value={code}
					onChange={(event) => setCode(event.target.value)}
					placeholder="Paste the address you landed on"
					aria-label="The address you landed on after approving"
				/>
				<button
					className="press-button press-quiet"
					type="submit"
					disabled={!code.trim()}
				>
					Use it
				</button>
			</form>
		</details>
	);
}

/** What to tell the learner when a command did not reach the engine or failed there. */
function failureText(error: SendFailure): string {
	return error.code === "unreachable"
		? "Couldn't reach the engine. Try again."
		: error.message;
}

/** The first thing a new learner sees: connect the AI model the tutor runs on. */
export function Connect({ client, providers, ai, search }: ConnectProps) {
	const headingId = useId();
	return (
		<div className="connect" data-tauri-drag-region={true}>
			<main className="connect-card">
				<h1 className="connect-title">Let's get you a tutor</h1>
				<p className="connect-lead">
					Flawlezz runs on an AI model you connect. It takes a minute, and
					nothing runs on our servers.
				</p>

				<section className="connect-step" aria-labelledby={headingId}>
					<h2 id={headingId} className="connect-step-name">
						The AI model
					</h2>
					<ProviderSignIn
						client={client}
						providers={providers}
						ai={ai}
						start="featured"
					/>
				</section>

				{/* Extras stay folded: the AI model is the one thing to do here. */}
				<details className="connect-more">
					<summary>More things you can connect</summary>
					<SearchSettings client={client} search={search} />
					<VoiceSettings />
					<PhoneSettings />
				</details>

				<p className="connect-privacy">
					What you share with your tutor, like messages and files, goes to the
					AI provider you connect.
				</p>
			</main>
		</div>
	);
}

/** Picking a provider and signing in to it, step by step, on whichever screen started it. */
export function ProviderSignIn({
	client,
	providers,
	ai,
	start,
}: ProviderSignInProps) {
	const view = connectStage(ai);
	const [failure, setFailure] = useState<string>();
	const startedHere = useRef(false);
	const openedUrl = useRef<string>(undefined);

	const send: Send = async (command) => {
		const result = await client.send(command);
		setFailure(result.ok ? undefined : failureText(result.error));
		return result.ok;
	};

	function signIn(provider: string, method: SignInMethod) {
		startedHere.current = true;
		send({ type: "sign-in", provider, method });
	}

	// Opens the provider's page once, on the screen that asked for it.
	const url =
		view.stage === "signing-in" && view.step.kind === "browser"
			? view.step.url
			: undefined;
	useEffect(() => {
		if (!(url && startedHere.current) || openedUrl.current === url) {
			return;
		}
		openedUrl.current = url;
		openInBrowser(url);
	}, [url]);

	const name = (id: string) => providers.find((p) => p.id === id)?.name ?? id;

	const problem = view.stage === "signing-in" ? undefined : view.problem;
	const picker =
		start === "featured" ? (
			<Choose providers={providers} problem={problem} onSignIn={signIn} />
		) : (
			<div className="connect-body">
				{problem ? (
					<p className="connect-problem" role="alert">
						{problem}
					</p>
				) : null}
				<ProviderList providers={providers} onSignIn={signIn} />
			</div>
		);
	return (
		<>
			{view.stage === "signing-in" ? (
				<SigningIn
					key={view.provider + view.method}
					providerName={name(view.provider)}
					step={view.step}
					send={send}
				/>
			) : (
				picker
			)}
			{failure ? (
				<p className="connect-problem connect-problem-below" role="alert">
					{failure}
				</p>
			) : null}
		</>
	);
}
