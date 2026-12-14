// Sends the sign in code. Production sends through Resend; a local deployment can instead
// write the code to its log with AUTH_LOG_CODES=1, so sign in works without an email account.

export async function sendCode(email: string, code: string): Promise<void> {
	const apiKey = process.env.RESEND_API_KEY;
	const from = process.env.AUTH_EMAIL_FROM;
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
	if (process.env.AUTH_LOG_CODES === "1") {
		console.log(`sign in code for ${email}: ${code}`);
		return;
	}
	throw new Error(
		"No email sender: set RESEND_API_KEY and AUTH_EMAIL_FROM (or AUTH_LOG_CODES=1 locally)",
	);
}
