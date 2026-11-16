/**
 * What the app is connected to. The engine owns it and sends the whole value to screens on
 * every change; it changes rarely, so there is no event folding as there is for conversations.
 */

/** `account`: sign in with an account or subscription on the provider's site. `key`: paste a key made there. */
export type SignInMethod = "account" | "key";

export interface SignInOption {
	readonly method: SignInMethod;
	/** What the button says, from the provider, such as "Sign in with ChatGPT". */
	readonly label: string;
	/** True when it uses a paid plan the learner already has, such as ChatGPT Plus. */
	readonly subscription?: true;
}

/** An AI provider the engine can connect, with the ways to sign in to it. */
export interface ProviderOption {
	readonly id: string;
	readonly name: string;
	readonly signIn: readonly SignInOption[];
}

export interface ModelOption {
	readonly id: string;
	readonly name: string;
}

/** A question the sign in needs answered, such as the key itself or a region. */
export type SignInAsk =
	| {
			readonly kind: "secret" | "text" | "code";
			readonly message: string;
			readonly placeholder?: string;
	  }
	| {
			readonly kind: "select";
			readonly message: string;
			readonly options: readonly {
				readonly id: string;
				readonly label: string;
				readonly description?: string;
			}[];
	  };

/**
 * A sign in in progress. `waiting` is waiting for the learner (the browser, a code, or `ask`);
 * `checking` is the engine trying the new credential.
 */
export interface SignIn {
	readonly provider: string;
	readonly method: SignInMethod;
	readonly phase: "waiting" | "checking";
	/** The provider page to finish signing in on. */
	readonly browserUrl?: string;
	/** A code to type on the provider's page, for providers that sign in that way. */
	readonly deviceCode?: { readonly code: string; readonly url: string };
	readonly ask?: SignInAsk;
	/** The latest thing the provider said about the sign in. */
	readonly note?: string;
}

/** A provider the learner signed in to, with the models it offers. */
export interface ConnectedProvider {
	readonly id: string;
	readonly name: string;
	readonly models: readonly ModelOption[];
}

/** What a model is for: the tutor thinks with one, background work runs on a fast one. */
export type ModelRole = "tutor" | "background";

/** A model the app uses for one role: one model of one connected provider. */
export interface ChosenModel extends ModelOption {
	readonly provider: string;
	/** Whether it reads pictures, such as handwriting on the pad. */
	readonly seesImages: boolean;
}

/**
 * What the AI runs on: every provider signed in to, at once, and the one model the tutor
 * thinks with. A sign in adds a provider; while one runs, `signIn` shows its steps.
 */
export interface AiConnection {
	/** In the order they were connected; empty until the first sign in. */
	readonly connected: readonly ConnectedProvider[];
	/** Missing until the learner picks one, for providers without a default, or after its provider is disconnected. */
	readonly model?: ChosenModel;
	/**
	 * The fast model for background work while the learner talks (sums, filling in answers,
	 * tidying words): the learner's pick, else the tutor's provider's fast model, else the tutor's
	 * own model. Missing while there is no tutor model.
	 */
	readonly background?: ChosenModel & {
		/** The app's own choice, because the learner picked none. */
		readonly automatic?: true;
	};
	readonly signIn?: SignIn;
	/** Why the last sign in failed, in words for the learner. */
	readonly problem?: string;
}

/** The ways the tutor can search the whole web. Wikipedia and arXiv need none of them. */
export const searchEngineIds = [
	"brave",
	"tavily",
	"exa",
	"openrouter",
	"duckduckgo",
] as const;
export type SearchEngineId = (typeof searchEngineIds)[number];

/**
 * One way to search the web. `key`: its own key, made on `keyUrl`. `openrouter`: works while
 * the tutor is connected to OpenRouter with a key. `nothing`: the Mac searches a public page.
 */
export interface SearchEngineOption {
	readonly id: SearchEngineId;
	readonly name: string;
	readonly needs: "key" | "openrouter" | "nothing";
	/** Whether it can search now: its key is saved, or the tutor is on OpenRouter. */
	readonly ready: boolean;
	/** One line on cost and trade offs, for the learner. */
	readonly note: string;
	readonly keyUrl?: string;
}

export interface SearchSetup {
	/** `auto` uses the first ready engine: a saved key, then OpenRouter, then the Mac. */
	readonly chosen: "auto" | SearchEngineId;
	/** The engine searches go to now. */
	readonly using: SearchEngineId;
	readonly engines: readonly SearchEngineOption[];
	/** A key being tried with one search before it is saved. */
	readonly checking?: SearchEngineId;
	/** Why the last key did not work, in words for the learner. */
	readonly problem?: string;
}

/** A language image kept on the Mac after its first run. */
export interface CodeLanguage {
	/** The image reference, such as python:3.13-slim. */
	readonly image: string;
	readonly bytes: number;
}

/**
 * Running code (workspaces and the tutor's own runs) on the Mac: a small Linux machine the
 * learner downloads when they turn it on. `unavailable` says why this computer cannot; the
 * phone shows the Mac's state, since code runs there.
 */
export type CodeSetup =
	| { readonly status: "unavailable"; readonly reason: string }
	| {
			readonly status: "off";
			readonly downloadBytes: number;
			readonly problem?: string;
	  }
	| {
			readonly status: "downloading";
			readonly done: number;
			readonly total: number;
	  }
	| {
			readonly status: "ready";
			readonly languages: readonly CodeLanguage[];
			readonly builtHere?: true;
	  };

export interface Setup {
	readonly providers: readonly ProviderOption[];
	readonly ai: AiConnection;
	readonly search: SearchSetup;
	readonly code: CodeSetup;
}

export interface SetupEvent {
	readonly type: "setup";
	readonly setup: Setup;
}
