import { describe, expect, test } from "bun:test";
import { renderToStaticMarkup } from "react-dom/server";
import { Composer } from "./Composer.tsx";

const voice = { hear: async () => {}, stopHearing: async () => true };
const composer = (queued?: { words: string; sums: [] }) =>
	renderToStaticMarkup(
		<Composer
			replying={false}
			disabled={false}
			onSay={async () => true}
			onStop={() => {}}
			onFiles={() => {}}
			voice={voice}
			{...(queued ? { queued } : {})}
		/>,
	);

describe("Composer", () => {
	test("shows queued spoken words with Send and Discard", () => {
		const out = composer({ words: "maybe two then", sums: [] });
		expect(out).toContain("Ready to send");
		expect(out).toContain("maybe two then");
		expect(out).toContain(">Send</button>");
		expect(out).toContain("Discard");
	});

	test("shows nothing queued without words waiting", () => {
		expect(composer()).not.toContain("Ready to send");
	});
});
