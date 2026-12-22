// Sends the sign in code. A deployment sends through Resend; a local deployment can instead
// write the code to its log with AUTH_LOG_CODES=1, so sign in works without an email account.
// Codes go to the log only when the deployment is confirmed local: anywhere else they would
// sit in a log that everyone with dashboard access reads, so AUTH_LOG_CODES there is refused.

type Env = Record<string, string | undefined>;

const loopback = new Set(["127.0.0.1", "localhost", "[::1]"]);

/**
 * Whether this deployment runs on the developer's machine. It reads the URLs the Convex
 * runtime gives every deployment (CONVEX_CLOUD_URL, CONVEX_SITE_URL), never a request's
 * headers: both must be plain http on a loopback address. A missing or unreadable URL is not
 * local. (A deployment admin can override these for a custom domain; the same admin could set
 * any other setting, so that is no wider than the trust AUTH_LOG_CODES already needs.)
 */
export function isLocalDeployment(env: Env = process.env): boolean {
	return ["CONVEX_CLOUD_URL", "CONVEX_SITE_URL"].every((name) => {
		const value = env[name];
		if (!(value && URL.canParse(value))) {
			return false;
		}
		const url = new URL(value);
		return url.protocol === "http:" && loopback.has(url.hostname);
	});
}

export async function sendCode(
	email: string,
	code: string,
	env: Env = process.env,
): Promise<void> {
	const apiKey = env.RESEND_API_KEY;
	const from = env.AUTH_EMAIL_FROM;
	if (apiKey && from) {
		const response = await fetch("https://api.resend.com/emails", {
			method: "POST",
			headers: {
				Authorization: `Bearer ${apiKey}`,
				"Content-Type": "application/json",
			},
			body: JSON.stringify({
				from,
				to: email,
				subject: `${code} is your Flawlezz code`,
				text: `Your Flawlezz sign in code is ${code}. It works for 5 minutes.`,
			}),
		});
		if (!response.ok) {
			throw new Error(`Resend refused the email: ${response.status}`);
		}
		return;
	}
	if (env.AUTH_LOG_CODES === "1") {
		if (!isLocalDeployment(env)) {
			throw new Error(
				"AUTH_LOG_CODES works only on a local deployment; set RESEND_API_KEY and AUTH_EMAIL_FROM here",
			);
		}
		console.log(`sign in code for ${email}: ${code}`);
		return;
	}
	throw new Error(
		"No email sender: set RESEND_API_KEY and AUTH_EMAIL_FROM (or AUTH_LOG_CODES=1 locally)",
	);
}
