// The sign in email. Mail apps drop SVG and most CSS, so it is a table with inline styles and a
// picture attached to the email itself. The code stays real text: it can be copied and filled
// in by the phone, and it shows when a mail app blocks pictures.

import { envelopeJpeg } from "./emailPicture.ts";

const pictureId = "envelope";
const display = "Fredoka,Verdana,sans-serif";

const html = (code: string) => `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<meta name="supported-color-schemes" content="light dark">
<title>Sign in to Flawlezz</title>
<style>
@import url("https://fonts.googleapis.com/css2?family=Fredoka:wght@600&family=Lexend&display=swap");
:root { color-scheme: light dark; }
</style>
</head>
<body style="margin:0;padding:0">
<div style="display:none;max-height:0;overflow:hidden">This code works for 5 minutes. Keep it private.</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0">
<tr><td align="center" style="padding:28px 12px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" border="0" bgcolor="#1B1950" style="max-width:480px;background-color:#1B1950;border-radius:20px;overflow:hidden">
<tr><td style="padding:0"><img src="cid:${pictureId}" width="480" alt="A gold envelope flying through the night sky." style="display:block;width:100%;height:auto;border:0;border-radius:20px 20px 0 0;color:#B9B4FF"></td></tr>
<tr><td align="left" style="padding:18px 28px 32px;font-family:Lexend,Verdana,sans-serif;font-size:17px;line-height:1.55;color:#FFFFFF">
<h1 style="margin:0;font-family:${display};font-size:26px;line-height:1.2;font-weight:600;color:#FFFFFF">Sign in to Flawlezz</h1>
<p style="margin:10px 0 12px;font-family:${display};font-size:56px;line-height:1.2;font-weight:600;letter-spacing:5px;white-space:nowrap;color:#FFC53D">${code}</p>
<p style="margin:0;color:#FFFFFF">Enter this code in the Flawlezz app. It works for 5 minutes.</p>
<p style="margin:20px 0 0;font-size:15px;color:#B9B4FF">Didn’t ask for a code? You can safely ignore this email. No one can sign in without the code.</p>
</td></tr>
</table>
</td></tr>
</table>
</body>
</html>`;

const text = (code: string) => `Sign in to Flawlezz

${code}

Enter this code in the Flawlezz app. It works for 5 minutes.

Didn’t ask for a code? You can safely ignore this email.
No one can sign in without the code.
`;

/** The sign in email for a code, as the fields of a Resend email without its addresses. */
export const codeEmail = (code: string) => ({
	subject: `${code} to sign in to Flawlezz`,
	html: html(code),
	text: text(code),
	attachments: [
		{
			filename: "envelope.jpg",
			content: envelopeJpeg,
			content_type: "image/jpeg",
			content_id: pictureId,
		},
	],
});
