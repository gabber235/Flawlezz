import { Fragment, useEffect, useMemo, useRef, useState } from "react";
import type { ConnectedProvider } from "@flawlezz/protocol";

interface ModelPickerProps {
	readonly providers: readonly ConnectedProvider[];
	readonly current?:
		| { readonly provider: string; readonly id: string }
		| undefined;
	readonly onPick: (provider: string, model: string) => void;
}

/** What separates the words of a search. */
const whitespace = /\s+/;

/** The most models listed at once; the search narrows the rest. */
const shownAtOnce = 200;

/**
 * A searchable list of the models every connected provider offers, under the provider's name
 * when there are several. Some providers offer hundreds. The chosen one is scrolled into view,
 * and the search takes focus only while none is chosen.
 */
export function ModelPicker({ providers, current, onPick }: ModelPickerProps) {
	const [query, setQuery] = useState("");
	const total = providers.reduce((sum, p) => sum + p.models.length, 0);
	const groups = useMemo(() => {
		const words = query.toLowerCase().split(whitespace).filter(Boolean);
		let left = shownAtOnce;
		return providers.map((provider) => {
			const models = provider.models
				.filter((m) =>
					words.every((w) =>
						`${m.name} ${m.id} ${provider.name}`.toLowerCase().includes(w),
					),
				)
				.slice(0, Math.max(0, left));
			left -= models.length;
			return { provider, models };
		});
	}, [providers, query]);
	const titled = providers.length > 1;
	const list = useRef<HTMLDivElement>(null);
	const chosenKey = current ? `${current.provider}/${current.id}` : undefined;

	useEffect(() => {
		if (chosenKey === undefined) {
			return;
		}
		// Scrolls only the list, never the page around it.
		const box = list.current;
		const chosen = box?.querySelector<HTMLElement>('[aria-selected="true"]');
		if (box && chosen) {
			box.scrollTop =
				chosen.offsetTop -
				box.offsetTop -
				(box.clientHeight - chosen.offsetHeight) / 2;
		}
	}, [chosenKey]);

	return (
		<div className="model-picker">
			<input
				className="field"
				value={query}
				onChange={(event) => setQuery(event.target.value)}
				placeholder={`Search ${total} model${total === 1 ? "" : "s"}`}
				aria-label="Search models"
				// biome-ignore lint/a11y/noAutofocus: The picker opens on the learner's request, and the search box is where they start typing.
				autoFocus={current === undefined}
			/>
			<div
				ref={list}
				className="model-items"
				role="listbox"
				aria-label="Models"
			>
				{groups.map(({ provider, models }) =>
					models.length === 0 ? null : (
						<Fragment key={provider.id}>
							{titled && <div className="model-group">{provider.name}</div>}
							{models.map((model) => (
								<div key={`${provider.id}/${model.id}`}>
									<button
										type="button"
										role="option"
										aria-selected={
											current?.provider === provider.id &&
											current.id === model.id
										}
										className="model-item"
										title={model.id}
										onClick={() => onPick(provider.id, model.id)}
									>
										<span>{model.name}</span>
										<span className="model-id">{model.id}</span>
									</button>
								</div>
							))}
						</Fragment>
					),
				)}
				{groups.every((g) => g.models.length === 0) && (
					<div className="connect-hint provider-none">
						No model matches “{query}”.
					</div>
				)}
			</div>
		</div>
	);
}
