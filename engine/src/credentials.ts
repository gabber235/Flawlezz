import type {
	Credential,
	CredentialInfo,
	CredentialStore,
} from "@earendil-works/pi-ai";

function isCredential(value: unknown): value is Credential {
	if (!value || typeof value !== "object") {
		return false;
	}
	const { type } = value as { type?: unknown };
	return type === "api_key" || type === "oauth";
}

/** The slice of `Bun.secrets` the store uses: the system keychain on the Mac. */
export interface Keychain {
	get: (entry: { service: string; name: string }) => Promise<string | null>;
	set: (entry: {
		service: string;
		name: string;
		value: string;
	}) => Promise<void>;
	delete: (entry: { service: string; name: string }) => Promise<boolean>;
}

export interface KeychainCredentialsOptions {
	readonly keychain: Keychain;
	/** Providers that may have an entry. The keychain cannot list entries, so `list` asks for each. */
	readonly providerIds: readonly string[];
	readonly service?: string;
}

/**
 * Keeps one credential per provider in the keychain, as JSON under `service`. Nothing is
 * cached: the keychain is the only copy. Writes to one provider run one at a time, as pi-ai
 * requires, so a token refresh and a new sign in cannot overwrite each other.
 */
export function keychainCredentials({
	keychain,
	providerIds,
	service = "app.flawlezz",
}: KeychainCredentialsOptions): CredentialStore {
	const queues = new Map<string, Promise<unknown>>();

	/** Runs `task` after every earlier write to `providerId`, whether those succeeded or not. */
	function serialized<T>(
		providerId: string,
		task: () => Promise<T>,
	): Promise<T> {
		const run = (queues.get(providerId) ?? Promise.resolve())
			.catch(() => {
				// An earlier write's failure went to its own caller; this one runs regardless.
			})
			.then(task);
		queues.set(providerId, run);
		return run;
	}

	async function read(providerId: string): Promise<Credential | undefined> {
		const stored = await keychain.get({ service, name: providerId });
		if (!stored) {
			return undefined;
		}
		try {
			const credential: unknown = JSON.parse(stored);
			return isCredential(credential) ? credential : undefined;
		} catch {
			return undefined;
		}
	}

	return {
		read,
		async list() {
			const found: CredentialInfo[] = [];
			for (const providerId of providerIds) {
				// biome-ignore lint/performance/noAwaitInLoops: the keychain is asked one entry at a time, so the Mac shows at most one access prompt at once.
				const credential = await read(providerId);
				if (credential) {
					found.push({ providerId, type: credential.type });
				}
			}
			return found;
		},
		modify: (providerId, fn) =>
			serialized(providerId, async () => {
				const current = await read(providerId);
				const next = await fn(current);
				if (!next) {
					return current;
				}
				await keychain.set({
					service,
					name: providerId,
					value: JSON.stringify(next),
				});
				return next;
			}),
		delete: (providerId) =>
			serialized(providerId, async () => {
				await keychain.delete({ service, name: providerId });
			}),
	};
}
