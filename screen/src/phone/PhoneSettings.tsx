import { useEffect, useRef, useState } from "react";
import { ConfirmButton } from "../settings/ConfirmButton.tsx";
import {
	linkProblem,
	macPhones,
	type MacPhones,
	type PairedPhone,
	type PhoneOffer,
} from "./link.ts";
import type { SettingsLayout } from "../connect/SearchSettings.tsx";
import "../connect/search.css";
import "./phone.css";

/**
 * One quiet line, like web search: the paired phones, or an invitation. Pairing shows a QR code
 * that works once; the moment a phone uses it, the code gives way to the phone's name.
 */
function Phones({ link, layout }: { link: MacPhones; layout: SettingsLayout }) {
	const [phones, setPhones] = useState<readonly PairedPhone[]>();
	const [offer, setOffer] = useState<PhoneOffer | undefined>();
	const [paired, setPaired] = useState<PairedPhone>();
	const [problem, setProblem] = useState<string>();
	const known = useRef<ReadonlySet<string>>(new Set());
	const showing = useRef(false);
	showing.current = offer !== undefined;

	useEffect(() => {
		const take = (next: PairedPhone[]) => {
			setPhones(next);
			// A phone that was not there before has just used the code.
			const fresh = next.find((phone) => !known.current.has(phone.id));
			known.current = new Set(next.map((phone) => phone.id));
			if (fresh && showing.current) {
				setOffer(undefined);
				setPaired(fresh);
			}
		};
		link.phones().then(
			(first) => {
				known.current = new Set(first.map((phone) => phone.id));
				setPhones(first);
			},
			(error: unknown) => setProblem(linkProblem(error)),
		);
		return link.listen(take);
	}, [link]);

	async function pair() {
		setProblem(undefined);
		setPaired(undefined);
		await link
			.offer()
			.then(setOffer, (error: unknown) => setProblem(linkProblem(error)));
	}

	if (!phones) {
		return null;
	}
	return (
		<div className="search-settings phone-settings" data-layout={layout}>
			<div className="search-summary">
				{layout === "summary" && <p className="search-title">Phone</p>}
				{offer ? (
					<button
						className="text-button search-change"
						type="button"
						onClick={() => setOffer(undefined)}
					>
						Cancel
					</button>
				) : (
					<button
						className="text-button search-change"
						type="button"
						onClick={() => pair()}
					>
						{phones.length > 0 ? "Pair another" : "Pair a phone"}
					</button>
				)}
			</div>

			{offer !== undefined && (
				<PairingCode offer={offer} onExpired={() => setOffer(undefined)} />
			)}
			{paired && !offer && (
				<p className="phone-paired" role="status">
					<span className="phone-paired-check" aria-hidden={true}>
						<svg aria-hidden="true" viewBox="0 0 16 16" width="14" height="14">
							<path
								d="M3.5 8.4 6.6 11.3 12.5 4.9"
								fill="none"
								stroke="currentColor"
								strokeWidth="2.2"
								strokeLinecap="round"
								strokeLinejoin="round"
							/>
						</svg>
					</span>
					Paired with <strong>{paired.name}</strong>. It reaches this Mac at
					home and away.
				</p>
			)}

			{phones.length === 0 && !offer && !paired && (
				<p className="search-using search-soft">
					Learn on your phone too. It pairs once, then reaches this Mac wherever
					you are.
				</p>
			)}
			{phones.length > 0 && (
				<ul className="phone-list">
					{phones.map((phone) => (
						<li key={phone.id} className="phone-row">
							<span
								className="phone-dot"
								data-on={phone.connected || undefined}
								aria-hidden={true}
							/>
							<span className="phone-name">{phone.name}</span>
							<span className="search-soft">
								{phone.connected
									? "connected now"
									: `paired ${pairedOn(phone.pairedAt)}`}
							</span>
							<ConfirmButton
								label="Unpair"
								question="Unpair this phone?"
								onConfirm={() =>
									link
										.forget(phone.id)
										.catch((error: unknown) => setProblem(linkProblem(error)))
								}
							/>
						</li>
					))}
				</ul>
			)}
			{problem ? <p className="search-problem">{problem}</p> : null}
		</div>
	);
}

/** The QR code with a countdown; the text form is there for a phone that cannot scan. */
function PairingCode({
	offer,
	onExpired,
}: {
	offer: PhoneOffer;
	onExpired: () => void;
}) {
	const [left, setLeft] = useState(offer.expiresInSeconds);
	const [copied, setCopied] = useState(false);
	useEffect(() => {
		const started = Date.now();
		const tick = setInterval(() => {
			const remaining =
				offer.expiresInSeconds - Math.floor((Date.now() - started) / 1000);
			setLeft(remaining);
			if (remaining <= 0) {
				onExpired();
			}
		}, 1000);
		return () => clearInterval(tick);
	}, [offer, onExpired]);

	const minutes = Math.ceil(left / 60);
	return (
		<div className="phone-offer">
			<div
				className="phone-qr"
				role="img"
				aria-label="Pairing code to scan with your phone"
				// biome-ignore lint/security/noDangerouslySetInnerHtml: The QR code is an SVG drawn by the Mac's own shell, not learner or tutor input, and has no other way into the page as markup.
				dangerouslySetInnerHTML={{ __html: offer.svg }}
			/>
			<div className="phone-offer-text">
				<p className="phone-offer-step">
					Open Flawlezz on your phone and scan this code.
				</p>
				<p className="search-soft">
					It works once, for the next{" "}
					{minutes === 1 ? "minute" : `${minutes} minutes`}.
				</p>
				<button
					className="text-button phone-copy"
					type="button"
					onClick={() =>
						navigator.clipboard.writeText(offer.code).then(
							() => setCopied(true),
							() => setCopied(false),
						)
					}
				>
					{copied ? "Copied" : "Copy the code as text"}
				</button>
			</div>
		</div>
	);
}

function pairedOn(seconds: number): string {
	return new Date(seconds * 1000).toLocaleDateString("en-GB", {
		day: "numeric",
		month: "short",
	});
}

/** Pairing a phone with this Mac, where the Mac has a phone link at all. */
export function PhoneSettings({
	layout = "summary",
}: {
	layout?: SettingsLayout;
}) {
	return macPhones ? <Phones link={macPhones} layout={layout} /> : null;
}
