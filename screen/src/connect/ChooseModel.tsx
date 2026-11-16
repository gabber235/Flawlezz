import type { AiConnection } from "@flawlezz/protocol";
import type { EngineClient } from "../engine/client.ts";
import { ModelPicker } from "./ModelPicker.tsx";
import "./connect.css";

/** Shown when the tutor has no model: after connecting a provider without a default, or after its provider was disconnected. */
export function ChooseModel({
	client,
	ai,
}: {
	client: EngineClient;
	ai: AiConnection;
}) {
	const names = ai.connected.map((p) => p.name).join(" and ");
	return (
		<div className="connect" data-tauri-drag-region={true}>
			<main className="connect-card">
				<h1 className="connect-title">Pick the tutor's model</h1>
				<p className="connect-lead">
					{names} {ai.connected.length === 1 ? "is" : "are"} connected. Choose
					the model your tutor thinks with; you can change it later.
				</p>
				<section className="connect-step">
					<ModelPicker
						providers={ai.connected}
						onPick={(provider, model) =>
							client.send({ type: "choose-model", provider, model })
						}
					/>
				</section>
				{ai.connected.length === 1 && (
					<p className="connect-privacy">
						Wrong provider?{" "}
						<button
							type="button"
							className="text-button"
							onClick={() =>
								client.send({
									type: "disconnect",
									provider: ai.connected[0]!.id,
								})
							}
						>
							Disconnect
						</button>
					</p>
				)}
			</main>
		</div>
	);
}
