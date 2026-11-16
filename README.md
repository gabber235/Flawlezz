# Flawlezz

An AI tutor that teaches like an experienced teacher. It is an installed application for Mac and phone, not a website. Learners give it material and it teaches them through short lessons with interactive visuals, remembering what they know.

**Status:** the first version of the application is built: a Mac app with the tutor, lessons, material, web search, voice, a code workspace and a writing pad, and a phone app that reaches the Mac. It has run on the Mac and in the iPhone simulator, not yet on real phones.

## Where to look

| Read this                                                                    | For                                                                                           |
| ---------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- |
| [docs/product.md](docs/product.md)                                           | What we are making, every requirement, and the questions design must answer                   |
| [docs/teaching.md](docs/teaching.md)                                         | How the tutor must teach, what the five trial lessons taught us                               |
| [docs/visuals.md](docs/visuals.md)                                           | How interactive visuals must work, and the visual kit                                         |
| [docs/application.md](docs/application.md)                                   | How the application is put together, and what is not tested                                   |
| [docs/drive/app-build.md](docs/drive/app-build.md)                           | How the application was built: decisions in the owner's words, what was dropped, what is open |
| [docs/drive/workspace-code.md](docs/drive/workspace-code.md)                 | How the Workspace runs code in nearly any language                                            |
| [docs/voice-contract.md](docs/voice-contract.md)                             | The interface between the shell's speech recognizers and the screen                           |
| [docs/research/](docs/research/)                                             | Research on visuals, probing and forgetting                                                   |
| [docs/drive/app-design/record.yaml](docs/drive/app-design/record.yaml)       | Archive: the design log the build followed                                                    |
| [docs/drive/learning-tool/record.yaml](docs/drive/learning-tool/record.yaml) | Archive: the full discovery log with feedback in the first learner's words                    |

## The code

| Folder      | What it is                                                                                                                               |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `engine/`   | TypeScript on Bun, a sidecar of the Mac app: owns all state, the tutor loop (pi-ai), material, memory and credentials (the Mac keychain) |
| `screen/`   | One React interface for the Mac and the phone; it only shows the engine's conversation stream                                            |
| `shell/`    | Rust and Tauri 2: starts the engine, hears speech, links the phone to the Mac over iroh                                                  |
| `protocol/` | The types and checked commands the engine and the screen share                                                                           |
| `sandbox/`  | `flawlezz-sandbox`: runs code in a libkrun micro VM, one per run                                                                         |

## Reference material, not code to build on

- `experiments/starlink/`: the tutor rules (`tutor.md`), the trial lessons, the map and memory files, and the visuals from the trials.
- `spikes/visual-kit/`: the working visual kit. Useful for mocks.
- `spikes/scratchpad/`: the paused live scratch pad experiment.

The application is written from scratch. Never copy prototype code into it.

## Working in this repository

- `main` holds the current state. Work happens in a worktree, one change at a time.
- Tools go in `devenv.nix`. Run `dev` for the Mac app with live reload, and `sandbox-build` once to build the code runner the engine uses.
- [Fearlezz](https://github.com/fearlezz-dev/fearlezz) proves every change with the checks in `fearlezz.toml`: types, Biome, the engine, screen and protocol tests, rustfmt, clippy and tests for the shell and the sandbox (with real VM runs), a secret scan, and pictures of the screen. `fearlezz run` proves the work in progress and reuses what did not change; `check` runs every check fresh, as a CI job would (there is no CI yet). Its skill in `.claude/skills/fearlezz` explains the loop.
- Pictures of the screen: `screen/look` plays a learner through the built screen in WebKit against the stage (`engine/src/stage`), a real engine whose tutor follows a script, so nothing reaches a model. A new screen or state gets a scene in `engine/src/stage/scenes.ts` and a test beside the others. Fearlezz compares every picture with the same test on the base commit, so no pictures are kept in the repository.
- The engine keeps its data in `~/Library/Application Support/app.flawlezz`; `FLAWLEZZ_DATA_DIR` points it elsewhere.
- The OpenRouter key in `secretspec.toml` is only for the spikes; the application signs in through its own connect page.
