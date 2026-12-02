/**
 * Compiles the engine into the shell's sidecar binary and signs it.
 *
 * Signing with the developer's Apple Development certificate under a fixed identifier gives
 * every build the same code identity, so macOS remembers "Always Allow" for the engine's
 * keychain items. An ad-hoc signature changes with every build and makes macOS ask again.
 * Without such a certificate the binary stays ad-hoc signed and still runs.
 */
import { $ } from "bun";

const triple = (await $`rustc -vV`.text()).match(/^host: (.+)$/m)?.[1];
if (!triple) {
	throw new Error("rustc did not report a host triple; build inside devenv");
}
const out = `../shell/binaries/flawlezz-engine-${triple}`;

// The checksums of the runner files sandbox-build made, so the engine only installs those exact files.
const manifestFile = Bun.file("../sandbox/target/release/runner-manifest.json");
const manifest = (await manifestFile.exists())
	? await manifestFile.text()
	: "[]";
if (manifest === "[]") {
	// biome-ignore lint/suspicious/noConsole: a build script reports to the developer's terminal.
	console.warn(
		"no runner manifest; run sandbox-build first, or this engine offers no code runner download",
	);
}

// The app's version lives in the shell's Cargo.toml (release-please bumps it), and the release
// pipeline puts that version's runner files on its GitHub release.
const cargo = Bun.TOML.parse(await Bun.file("../shell/Cargo.toml").text()) as {
	package: { version: string };
};
const runnerBase = `https://github.com/gabber235/Flawlezz/releases/download/v${cargo.package.version}/`;

await $`bun build src/main.ts --compile --define ${`FLAWLEZZ_RUNNER_MANIFEST=${manifest.trim()}`} --define ${`FLAWLEZZ_RUNNER_BASE=${JSON.stringify(runnerBase)}`} --outfile ${out}`;

const identities = await $`security find-identity -v -p codesigning`
	.nothrow()
	.text();
const identity = identities.match(
	/^\s*\d+\) ([0-9A-F]{40}) "Apple Development: /m,
)?.[1];
if (identity) {
	await $`codesign --force --sign ${identity} --identifier app.flawlezz.engine ${out}`.quiet();
	// biome-ignore lint/suspicious/noConsole: a build script reports to the developer's terminal.
	console.log("signed the engine with the Apple Development certificate");
} else {
	// biome-ignore lint/suspicious/noConsole: a build script reports to the developer's terminal.
	console.warn(
		"no Apple Development certificate found; the engine stays ad-hoc signed and macOS may ask for keychain access after each build",
	);
}
