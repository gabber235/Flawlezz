import type {
	Conversation,
	ConversationId,
	Library,
	MessageId,
	VisualPart,
} from "@flawlezz/protocol";
import { VisualPane } from "../visual/VisualPane.tsx";
import type { PadSending } from "../workspace/PadView.tsx";
import { newestShowing, runsOf, sendsOf } from "../workspace/workspace.ts";

interface VisualSlotProps {
	readonly conversationId: ConversationId;
	readonly conversation: Conversation;
	readonly library: Library;
	readonly rendered: VisualSlotEntry | undefined;
	readonly closing: boolean;
	readonly readOnly: boolean;
	readonly replying: boolean;
	readonly seesImages: boolean;
	readonly onClose: () => void;
	readonly onProblem: (name: string, problem: string) => void;
	readonly onRunCode: (
		mode: "run" | "check",
		files: Readonly<Record<string, string>>,
	) => Promise<boolean>;
	readonly onSendPad: (sending: PadSending) => Promise<boolean>;
}

export interface VisualSlotEntry {
	readonly id: MessageId;
	readonly part: VisualPart;
}

/**
 * The animated grid slot beside the chat (or docked below on narrow screens).
 * Keeps the slot mounted at all times so CSS grid track transitions run cleanly,
 * and mounts `VisualPane` inside it for the active or closing visual.
 */
export function VisualSlot({
	conversationId,
	conversation,
	library,
	rendered,
	closing,
	readOnly,
	replying,
	seesImages,
	onClose,
	onProblem,
	onRunCode,
	onSendPad,
}: VisualSlotProps) {
	if (!rendered) {
		return <div className="visual-slot" />;
	}
	// Commands go to the newest showing of a visual, so an older one is only for looking back.
	const looking =
		readOnly || !newestShowing(conversation.messages, rendered.id);
	return (
		<div className="visual-slot">
			<VisualPane
				key={rendered.id}
				visual={rendered.part}
				library={library}
				closing={closing}
				onClose={onClose}
				onProblem={(problem) => onProblem(rendered.part.name, problem)}
				workspace={{
					draftKey: `flawlezz.workspace.${conversationId}.${rendered.id}`,
					runs: runsOf(conversation.messages, rendered.id),
					running:
						conversation.running?.workspace === rendered.part.name
							? conversation.running
							: undefined,
					onRun: looking ? undefined : onRunCode,
					replying,
					readOnly: looking,
				}}
				pad={{
					draftKey: `flawlezz.pad.${conversationId}.${rendered.id}`,
					sends: sendsOf(conversation.messages, rendered.id),
					onSend: looking ? undefined : onSendPad,
					replying,
					readOnly: looking,
					canWrite: seesImages,
				}}
			/>
		</div>
	);
}
