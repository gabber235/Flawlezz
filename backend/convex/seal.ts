// Seals a learner's model key with AES-256-GCM. The sealed text is bound to its owner and
// provider (as additional data), so a sealed key copied to another row will not open.

const ivBytes = 12;

async function importSecret(secret: string): Promise<CryptoKey> {
	const raw = Uint8Array.from(atob(secret), (c) => c.charCodeAt(0));
	if (raw.length !== 32) {
		throw new Error("KEYS_SECRET must be 32 bytes, base64 encoded");
	}
	return crypto.subtle.importKey("raw", raw, "AES-GCM", false, [
		"encrypt",
		"decrypt",
	]);
}

const toBase64 = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes));

const owner = (userId: string, provider: string) =>
	new TextEncoder().encode(`${userId}:${provider}`);

export async function seal(
	secret: string,
	userId: string,
	provider: string,
	plain: string,
): Promise<string> {
	const iv = crypto.getRandomValues(new Uint8Array(ivBytes));
	const cipher = await crypto.subtle.encrypt(
		{ name: "AES-GCM", iv, additionalData: owner(userId, provider) },
		await importSecret(secret),
		new TextEncoder().encode(plain),
	);
	const out = new Uint8Array(ivBytes + cipher.byteLength);
	out.set(iv);
	out.set(new Uint8Array(cipher), ivBytes);
	return toBase64(out);
}

export async function unseal(
	secret: string,
	userId: string,
	provider: string,
	sealed: string,
): Promise<string> {
	const bytes = Uint8Array.from(atob(sealed), (c) => c.charCodeAt(0));
	const plain = await crypto.subtle.decrypt(
		{
			name: "AES-GCM",
			iv: bytes.subarray(0, ivBytes),
			additionalData: owner(userId, provider),
		},
		await importSecret(secret),
		bytes.subarray(ivBytes),
	);
	return new TextDecoder().decode(plain);
}
