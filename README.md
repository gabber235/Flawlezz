# Flawlezz

An AI tutor that teaches like an experienced teacher. Learners give it material; it finds out what they already know, teaches them in short lessons with interactive visuals, and remembers what they know as time passes.

It is an installed application for the Mac and the phone, never a website.

**Status:** the first version is built: a Mac app with the tutor, lessons, material, web search, voice, a code workspace and a writing pad, and a phone app that reaches the Mac. It has run on the Mac and in the iPhone simulator, not yet on a real phone. What is not tested is listed in [docs/application.md](docs/application.md#not-tested).

## Start

Everything comes from [devenv](https://devenv.sh): the toolchains, the scripts and Fearlezz.

```sh
devenv shell          # once per checkout; later shells reuse the build
sandbox-build         # once: builds the code runner the engine uses
dev                   # the Mac app, with live reload of the screen
fearlezz run          # proves the work in progress (see Testing)
```

The engine keeps its data in `~/Library/Application Support/app.flawlezz`; `FLAWLEZZ_DATA_DIR` points it elsewhere. The application signs in to a model on its own connect page and keeps the credentials in the Mac keychain. The OpenRouter key in `secretspec.toml` is only for the spikes.

## How it fits together

```mermaid
flowchart LR
  screen["screen<br/>React, Mac and phone"] -- "commands" --> engine
  engine -- "conversation stream" --> screen
  shell["shell<br/>Rust, Tauri 2"] -- "starts, speech" --> engine
  phone["phone app"] -- "iroh link" --> shell
  engine["engine<br/>TypeScript on Bun"] -- "tutor turns" --> models["AI models<br/>(pi-ai)"]
  engine -- "code runs" --> sandbox["sandbox<br/>libkrun micro VM"]
```

| Folder      | What it is                                                                                                                |
| ----------- | ------------------------------------------------------------------------------------------------------------------------- |
| `engine/`   | TypeScript on Bun, a sidecar of the Mac app. Owns all state: the tutor loop (pi-ai), material, memory and credentials.    |
| `screen/`   | One React interface for the Mac and the phone. It only shows the engine's conversation stream and sends checked commands. |
| `protocol/` | The types and checked commands the engine and the screen share.                                                           |
| `shell/`    | Rust and Tauri 2. Starts the engine, hears speech, links the phone to the Mac over iroh.                                  |
| `sandbox/`  | `flawlezz-sandbox`: runs the learner's code in a libkrun micro VM, one per run.                                           |

## Testing

Every change is proven by [Fearlezz](https://github.com/fearlezz-dev/fearlezz) with the checks in `fearlezz.toml`. Its skill in `.claude/skills/fearlezz` explains the loop.

| Check                               | What it proves                                                                             |
| ----------------------------------- | ------------------------------------------------------------------------------------------ |
| `tsc`, `biome-lint`, `biome-format` | Types, lints and formatting of the TypeScript                                              |
| `bun-test`                          | The engine, screen and protocol tests, and which changed lines no test ran                 |
| `fmt`, `clippy`, `tests`            | The same for each Rust project (`shell`, `sandbox`); the sandbox tests boot real micro VMs |
| `playwright`                        | Pictures of the screen on the Mac and the phone, light and dark                            |
| `gitleaks`, `settings`              | No secrets in the change, and tool settings match `fearlezz.toml`                          |

- `fearlezz run` proves the work in progress and reuses what did not change. `check` (a devenv script) proves the commit fresh, as CI does.
- **No real model in any test.** The engine's tests and the pictures talk to a scripted tutor (the pi-ai faux provider), so they are fast and the same every run.
- **Pictures of the screen.** `screen/look` plays a learner through the built screen in WebKit against the stage (`engine/src/stage`): a real engine whose tutor follows a script from `engine/src/stage/scenes.ts`. A new screen or state gets a scene and a look test beside the others. Fearlezz compares every picture with the same test on the base commit, so no pictures are kept in the repository.
- **A bug fix comes with a test** that fails without the fix. Fearlezz runs a `fix:` change's tests on the base commit to show it.
- **CI** runs the same proof on every pull request and push to `main` (`.github/workflows/proof.yml`), on Namespace runners: a Mac leg runs every check, and a Linux leg boots the sandbox's VMs with KVM, since a Mac runner cannot start a VM of its own. The `gate` job is the one to require.
- **Review on the proof host.** CI sends each proof to the [Fearlezz proof host](https://fearlezz.seamlezz.com); the job summary links its page. There every changed picture shows before and after: a person marks it as looking right or leaves a note on a region, and an admin accepts a weakening of the proof. After `fearlezz setup login`, local runs show there too, marked unproven, and `fearlezz --notes` brings the open notes back to the agent.

## Where to look

| Read this                                                    | For                                                                  |
| ------------------------------------------------------------ | -------------------------------------------------------------------- |
| [docs/product.md](docs/product.md)                           | What we are making, every requirement, and the open design questions |
| [docs/teaching.md](docs/teaching.md)                         | How the tutor must teach, and what the five trial lessons taught us  |
| [docs/visuals.md](docs/visuals.md)                           | How interactive visuals must work, and the visual kit                |
| [docs/application.md](docs/application.md)                   | How the application is put together, and what is not tested          |
| [docs/voice-contract.md](docs/voice-contract.md)             | The interface between the shell's speech recognizers and the screen  |
| [docs/drive/app-build.md](docs/drive/app-build.md)           | How the application was built: decisions in the owner's words        |
| [docs/drive/workspace-code.md](docs/drive/workspace-code.md) | How the Workspace runs code in nearly any language                   |
| [docs/research/](docs/research/)                             | Research on visuals, probing and forgetting                          |
| `docs/drive/*/record.yaml`                                   | Archive: the working logs of each piece of work, with every decision |

## Reference material, not code to build on

- `experiments/starlink/`: the tutor rules (`tutor.md`), the trial lessons, the map and memory files, and the visuals from the trials.
- `spikes/visual-kit/`: the working visual kit, useful for mocks. `spikes/scratchpad/`: the paused live scratch pad experiment.

The application is written from scratch. Never copy prototype code into it.

## Working in this repository

- `main` holds the current state. Work happens in a worktree, one change at a time, and lands through a pull request once Fearlezz says it is ready to merge.
- Tools, scripts and services go in `devenv.nix`; secrets in SecretSpec (`secretspec.toml`), never in a file.
- Prose and reference material (`*.md`, `docs/`, `experiments/`, `spikes/`) need no proof, so an edit to them alone runs no check.
