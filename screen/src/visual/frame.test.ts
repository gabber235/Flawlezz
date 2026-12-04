import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { framePolicy, type VisualTheme, visualDocument } from "./frame.ts";

const theme: VisualTheme = {
	bg: "#000",
	panel: "#111",
	ink: "#fff",
	soft: "#888",
	line: "#333",
	primary: "#55f",
	mint: "#2b9",
	coral: "#f75",
	sun: "#fc3",
	grey: "#ccc",
};

describe("visualDocument", () => {
	test("allows no network, only inline scripts and styles", () => {
		const doc = visualDocument({
			code: "Kit.scene({})",
			kit: "window.Kit = {}",
			theme,
		});
		expect(doc).toContain(
			`content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; font-src data:; img-src data:"`,
		);
	});

	test("a scene cannot close its script element early", () => {
		const doc = visualDocument({
			// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
			code: 'const s = "</script><script>alert(1)</script>";',
			kit: "",
			theme,
		});
		// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
		expect(doc).not.toContain("</script><script>alert(1)");
		// biome-ignore lint/security/noSecrets: a script injection sample in a test, not a secret
		expect(doc).toContain('"<\\/script><script>alert(1)<\\/script>"');
	});
});

describe("the frame's host page", () => {
	const host = readFileSync(
		new URL("../../public/visual-frame.html", import.meta.url),
		"utf8",
	);

	test("keeps the same policy as the scene's document", () => {
		expect(host).toContain(`content="${framePolicy}"`);
	});
});
