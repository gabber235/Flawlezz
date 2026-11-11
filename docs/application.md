# Application

Technical decisions and what the builds proved. Two builds exist as throwaway references on local branches. Neither is on `main`, and new code is written from scratch.

| Branch | What it is |
|---|---|
| `build-learning-tool` | A Bun server and React page with the tutor engine, 29 tests |
| `feat/tauri-app-prototype` | That same code in a Tauri app for Mac and iPad, hacked together |

## Decided

- **Tauri 2** is the application shell. It targets macOS, iOS, Android, Windows and Linux from one codebase. Only macOS and an iPad simulator have been tried.
- **Our own small agent loop** with our own tutor tools, behind a model port.
- **[pi-ai](https://www.npmjs.com/package/@earendil-works/pi-ai)** for providers. OpenRouter with Anthropic models first.
- **Bring your own key.**

## Working assumption, open to design

The Mac holds the engine, files, memory and key. The phone connects to it and shows the same screens.

- This is why the engine does not need to run on a phone.
- Compiled Bun binaries target macOS, Windows and Linux, not phones.
- The cost: the phone needs the laptop to be on and reachable.

## What the Tauri trial proved

![The Mac app showing a lesson and a visual](images/tauri-trial-mac.jpg)

![The iPad app showing a lesson with a visual playing](images/tauri-trial-ipad.jpg)

| Question | Result |
|---|---|
| TypeScript engine inside a double-click Mac app | Worked, as a Tauri sidecar built with `bun build --compile` |
| Engine stops with the app | Worked after normal quit, SIGTERM and SIGKILL (engine exits when its stdin closes) |
| Real tutor turn in the Mac window | Worked, reply streamed in |
| Paste-your-key screen | Worked. It saved a plain file; the real app should use the Keychain |
| Same screens on the iPad simulator, talking to the engine | Worked with real taps and typing, reply streamed in |
| Visual in a sandboxed iframe | Stepping and play worked on both |

**Numbers:** 69 MB app (68 MB of it the engine, 4.5 MB the shell). About 2 seconds from double click to usable. 179 MB idle for engine plus shell, not counting Apple's web engine. 361 MB after lessons.

**Only one fix was needed to connect:** `access-control-allow-origin: tauri://localhost` on engine responses. On the simulator, plain `http://127.0.0.1` and server-sent events worked unchanged.

## Not tested

- A **real phone.** The simulator shares the Mac's network and skips all of this: LAN binding, pairing and auth, TLS or a transport exception, discovery. Today any local process can reach the engine without auth. QR pairing with a pinned key is the common pattern, for example [iTerm2's companion design](https://iterm2.com/companion-relay-design.html).
- **iPhone screen size.** Only the iPad was available.
- **Android, Windows, Linux.** No Android SDK is installed here.
- **Giving it to others.** The app was only ad-hoc signed. Mac and iPhone distribution need a paid Apple developer account.
- A real content security policy (`csp` was `null`).
- Smoothness while playing a visual.

## Build setup surprises

- `tauri ios init` ran Homebrew and installed six libraries (`libimobiledevice`, `libusbmuxd`, `libtatsu`, `libtasn1`, `libimobiledevice-glue`, `libplist`). When the build starts, move these into the project setup.
- `devenv.nix` will need Rust with the iOS targets, including `aarch64-apple-ios-sim`, and `xcodegen`.
- Building `xcodegen` with Nix compiled Swift for about 25 minutes.
- `tauri ios build` refuses to run when no simulator matches the SDK (here SDK 27.2, simulator iOS 26.5). The trial bypassed it by hand. Install a matching runtime instead.
- A first launch on a newly booted simulator can take minutes.

## Engine lessons

From the tutor engine on `build-learning-tool`:

- **Concepts that worked:** a goal (material, map, memory notes), a lesson (a saved transcript that can resume), a turn (one run of the agent loop), and tools for listing and reading material, reading and writing notes, and getting the time.
- **The tutor owns its notes.** Letting it read and write `map.yaml` and `knowledge.yaml`, validated before saving, was enough for memory across lessons.
- **Plain files per goal** worked and are easy to inspect. This is not a final storage decision.
- **Streaming events to the screen:** a snapshot on connect, then deltas, so reconnecting is free.
- **Failed or stopped partial replies are dropped** from the saved transcript.
- **Thinking stays on the engine.** It is needed for later turns but never reaches the screen.
- **A compiled binary cannot read files next to its source.** Embed `rules.md` and the kit as text imports.

### pi-ai notes (version 1.5.2)

- `builtinModels()` is imported from `/providers/all`.
- The installed version does not export `Type`. Use `typebox` directly.
- The test provider's options type is `RegisterFauxProviderOptions`.
- `validateToolArguments` coerces arguments, for example number to string, so an invalid-argument test must send something that cannot be coerced.

### Model access

- `anthropic/claude-haiku-5.5` through OpenRouter answered real tutor turns. Claude Opus 5.5 has taught only in the trial lessons, never in an application.
- The key is at `secretspec/flawlezz/default/OPENROUTER_API_KEY` in the Seamlezz vault, read with `secretspec run --reason "..." -- <command>`.
