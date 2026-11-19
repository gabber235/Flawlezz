// biome-ignore-all lint/style/useFilenamingConvention: the test is named after Connect.tsx, the module it tests
import { describe, expect, test } from "bun:test";
import type {
	AiConnection,
	ProviderOption,
	SearchSetup,
	SignIn,
} from "@flawlezz/protocol";
import { renderToStaticMarkup } from "react-dom/server";
import type { EngineClient } from "../engine/client.ts";
import { Connect, ProviderSignIn } from "./Connect.tsx";

const disabledConnect =
	/<button[^>]*type="submit"[^>]*disabled=""[^>]*>Connect/;
const readyNext = /<button class="press-button" type="submit">Next/;

const client = {} as EngineClient;
const providers: ProviderOption[] = [
	{
		id: "openrouter",
		name: "OpenRouter",
		signIn: [{ method: "account", label: "Sign in with OpenRouter" }],
	},
	{
		id: "openai",
		name: "OpenAI",
		signIn: [
			{ method: "account", label: "Sign in with ChatGPT", subscription: true },
			{ method: "key", label: "Paste a key" },
		],
	},
];
const search: SearchSetup = {
	chosen: "auto",
	using: "duckduckgo",
	engines: [],
};
const none: AiConnection = { connected: [] };

const signingIn = (signIn: Partial<SignIn>, offered = providers) =>
	renderToStaticMarkup(
		<ProviderSignIn
			client={client}
			providers={offered}
			ai={{
				connected: [],
				signIn: {
					provider: "openai",
					method: "account",
					phase: "waiting",
					...signIn,
				},
			}}
			start="featured"
		/>,
	);

describe("Connect", () => {
	test("a new learner is offered OpenRouter first, with the others one click away", () => {
		const out = renderToStaticMarkup(
			<Connect
				client={client}
				providers={providers}
				ai={none}
				search={search}
			/>,
		);
		expect(out).toContain("Let&#x27;s get you a tutor");
		expect(out).toContain("Connect with OpenRouter");
		expect(out).toContain("Use ChatGPT, Claude, Gemini or another provider");
		expect(out).not.toContain('role="alert"');
	});

	test("without OpenRouter on offer only the other providers are offered", () => {
		const out = renderToStaticMarkup(
			<Connect
				client={client}
				providers={providers.slice(1)}
				ai={none}
				search={search}
			/>,
		);
		expect(out).not.toContain("Connect with OpenRouter");
		expect(out).not.toContain("OpenRouter key");
		expect(out).toContain("Use ChatGPT, Claude, Gemini or another provider");
	});

	test("no providers at all says nothing matches rather than showing an empty list", () => {
		const out = renderToStaticMarkup(
			<ProviderSignIn client={client} providers={[]} ai={none} start="list" />,
		);
		expect(out).toContain("No provider matches");
	});

	test("why the last sign in failed shows as an alert", () => {
		const out = renderToStaticMarkup(
			<ProviderSignIn
				client={client}
				providers={providers}
				ai={{ connected: [], problem: "OpenAI did not accept that key." }}
				start="list"
			/>,
		);
		expect(out).toContain(
			'<p class="connect-problem" role="alert">OpenAI did not accept that key.</p>',
		);
	});
});

describe("signing in", () => {
	test("starting names the provider, or says what the provider said, with a way out", () => {
		expect(signingIn({})).toContain("Connecting OpenAI…");
		expect(signingIn({ note: "Opening the sign in page" })).toContain(
			"Opening the sign in page",
		);
		expect(signingIn({})).toContain(">Cancel</button>");
	});

	test("a provider the screen does not know is named by its id", () => {
		expect(signingIn({ provider: "mystery" })).toContain("Connecting mystery…");
	});

	test("checking says the provider is being tried", () => {
		expect(signingIn({ phase: "checking" })).toContain(
			"Checking that OpenAI works…",
		);
	});

	test("waiting on the browser offers to open it again, and the paste fallback only when asked", () => {
		const waiting = signingIn({ browserUrl: "https://auth.test" });
		expect(waiting).toContain("Finish signing in on OpenAI");
		expect(waiting).toContain("Open the page again");
		expect(waiting).not.toContain("Browser on another device?");
		expect(
			signingIn({
				browserUrl: "https://auth.test",
				ask: { kind: "code", message: "Paste the address" },
			}),
		).toContain("Browser on another device?");
	});

	test("a device code shows the code to copy", () => {
		const out = signingIn({
			deviceCode: { code: "WXYZ-1234", url: "https://device.test" },
		});
		expect(out).toContain("Enter this code on OpenAI");
		expect(out).toContain(">WXYZ-1234</button>");
	});

	test("a key is asked as a hidden field, and Connect waits until something is typed", () => {
		const out = signingIn({ ask: { kind: "secret", message: "Your key" } });
		expect(out).toContain("Your OpenAI key");
		expect(out).toContain('type="password"');
		expect(out).toMatch(disabledConnect);
		expect(out).toContain("keychain");
	});

	test("free text may be left blank, so Next is ready at once", () => {
		const out = signingIn({
			ask: { kind: "text", message: "Your server (blank for github.com)" },
		});
		expect(out).toContain("Your server (blank for github.com)");
		expect(out).toMatch(readyNext);
	});

	test("a choice lists each option with its detail", () => {
		const out = signingIn({
			ask: {
				kind: "select",
				message: "Which plan?",
				options: [
					{ id: "plus", label: "Plus", description: "For one person" },
					{ id: "team", label: "Team" },
				],
			},
		});
		expect(out).toContain("Which plan?");
		expect(out).toContain("For one person");
		expect(out).toContain("Team");
	});
});
