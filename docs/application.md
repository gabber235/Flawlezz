# Application

> This describes the first Flawlezz app, last released as [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1). Its code is no longer on `main`. See [the rewrite](rewrite/README.md) for the current app.

How the application is put together. The build itself, with every decision in the owner's words, is in [the app build record](drive/app-build.md).

## Decided

- **Tauri 2** is the application shell. It targets macOS, iOS, Android, Windows and Linux from one codebase. The Mac app and the iPhone simulator have run; Android, Windows and Linux have not been built.
- **One engine on the Mac.** The engine (TypeScript on Bun, compiled with `bun build --compile`) is a sidecar of the Mac app and owns all state: conversations, material, memory, credentials. The screen only shows its conversation stream.
- **The phone reaches the Mac.** It pairs once by QR code and then talks to the Mac's engine over iroh, by relay first and directly when it can. While the Mac is away, the phone shows what it last saw. The cost: the phone needs the Mac to be on.
- **Our own small agent loop** with our own tutor tools, on **[pi-ai](https://www.npmjs.com/package/@earendil-works/pi-ai)**: every provider pi-ai supports, several at once, each with its own sign in.
- **Credentials in the Mac keychain,** through Bun.secrets, owned by the engine.
- **Code runs in a libkrun micro VM,** one per run, downloaded when the learner turns Code on (see [workspace code](drive/workspace-code.md)).

## What the Tauri trial proved

Before the build, a throwaway trial (branches `build-learning-tool` and `feat/tauri-app-prototype`, not on `main`) tested the idea.

![The Mac app showing a lesson and a visual](images/tauri-trial-mac.jpg)

![The iPad app showing a lesson with a visual playing](images/tauri-trial-ipad.jpg)

| Question                                                  | Result                                                                             |
| --------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| TypeScript engine inside a double-click Mac app           | Worked, as a Tauri sidecar built with `bun build --compile`                        |
| Engine stops with the app                                 | Worked after normal quit, SIGTERM and SIGKILL (engine exits when its stdin closes) |
| Real tutor turn in the Mac window                         | Worked, reply streamed in                                                          |
| Paste-your-key screen                                     | Worked. It saved a plain file; the real app should use the Keychain                |
| Same screens on the iPad simulator, talking to the engine | Worked with real taps and typing, reply streamed in                                |
| Visual in a sandboxed iframe                              | Stepping and play worked on both                                                   |

**Numbers:** 69 MB app (68 MB of it the engine, 4.5 MB the shell). About 2 seconds from double click to usable. 179 MB idle for engine plus shell, not counting Apple's web engine. 361 MB after lessons.

**Only one fix was needed to connect:** `access-control-allow-origin: tauri://localhost` on engine responses. On the simulator, plain `http://127.0.0.1` and server-sent events worked unchanged.

## Not tested

- A **real phone.** Pairing and the iroh link ran between the Mac and the iPhone simulator, and over the real network in an example; no app has been signed for a real iPhone (that needs a development team).
- **Android, Windows, Linux.** None was built. Linux voice needs `libasound2-dev`; Windows code runs need WSL 2.
- **Giving it to others.** Mac and iPhone distribution need a paid Apple developer account, and the code runner download has no release address yet.
- A **real Apple Pencil** on the writing pad.
- **Automatically, only the screen in a browser.** The screen pictures (`screen/look`) play the Mac and iPhone layouts in WebKit against a scripted tutor and a stand in for the shell; there is no film of the real app, and the phone's iroh link is not pictured.
- **A real tutor.** Every automatic test talks to a scripted model; nothing measures how well a real model teaches.
- **The Mac sandbox in CI.** CI's Mac runner is itself a VM without nested virtualization, so there only the Linux leg boots the sandbox's VMs (with KVM); the Mac hypervisor path is proven on the developer's Mac.

## Build setup surprises

- `tauri ios init` installs any of `xcodegen`, `libimobiledevice` (found by `idevicesyslog`) and CocoaPods (`pod`) it cannot find on PATH with Homebrew. All three are in `devenv.nix`, so it no longer does.
- Building `xcodegen` with Nix compiled Swift for about 25 minutes.
- `tauri ios build` refuses to run when no simulator matches the SDK. Install a matching runtime.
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

- The application signs in on its own connect page and keeps credentials in the keychain; it reads no key from the environment.
- The spikes read `OPENROUTER_API_KEY` from 1Password through `secretspec run --reason "..." -- <command>`.
