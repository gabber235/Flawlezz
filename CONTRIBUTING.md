# Contributing

How to build Flawlezz, how a change is proven, and where things live. What Flawlezz is and how it teaches is in the [README](README.md).

## Start

Everything comes from [devenv](https://devenv.sh): the toolchains, the scripts and Fearlezz.

```sh
devenv shell          # once per checkout; later shells reuse the build
sandbox-build         # once: builds the code runner the engine uses
dev                   # the Mac app, with live reload of the screen
fearlezz run          # proves the work in progress (see Testing)
```

The engine keeps its data in `~/Library/Application Support/app.flawlezz`; `FLAWLEZZ_DATA_DIR` points it elsewhere. The application signs in to a model on its own connect page and keeps the credentials in the Mac keychain. The OpenRouter key in `secretspec.toml` is only for the spikes.

## Folders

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
| `playwright`                        | Pictures and films of the screen on the Mac and the phone, light and dark                  |
| `gitleaks`, `settings`              | No secrets in the change, and tool settings match `fearlezz.toml`                          |

- `fearlezz run` proves the work in progress and reuses what did not change. `check` (a devenv script) proves the commit fresh, as CI does.
- **No real model in any test.** The engine's tests and the pictures talk to a scripted tutor (the pi-ai faux provider), so they are fast and the same every run.
- **Pictures and films of the screen.** `screen/look` plays a learner through the built screen in WebKit against the stage (`engine/src/stage`): a real engine whose tutor follows a script from `engine/src/stage/scenes.ts`. Each `still` is a picture named `<viewport>/<theme>/<name>.png`, and every test is filmed as `<viewport>/<theme>/<test title>.webm`. A new screen or state gets a scene and a look test beside the others. Fearlezz compares every picture and film with the same test on the base commit, so none are kept in the repository.
- **A bug fix comes with a test** that fails without the fix. Fearlezz runs a `fix:` change's tests on the base commit to show it.
- **CI** runs the same proof on every pull request and push to `main` (`.github/workflows/proof.yml`), on standard GitHub-hosted runners. Linux runs the default checks and boots the sandbox VMs with KVM. macOS runs the checks selected for Mac in `fearlezz.toml`. The `gate` job is the one to require.
- **Review on the proof host.** CI sends each proof to the [Fearlezz proof host](https://fearlezz.seamlezz.com); the job summary links its page. There every changed picture shows before and after: a person marks it as looking right or leaves a note on a region, and an admin accepts a weakening of the proof. After `fearlezz setup login`, local runs show there too, marked unproven, and `fearlezz --notes` brings the open notes back to the agent.

## Commits and releases

- **Commit and pull request titles are [Conventional Commits](https://www.conventionalcommits.org)**: `feat: the tutor reads PDFs`, `fix: the map keeps its zoom`. The `commits` check holds them to it, since the versions and release notes come from these titles.
- **release-please** (`.github/workflows/release.yml`) keeps a release pull request open with the next version and its changelog. Merging it tags `v<version>`; a Mac job then builds and signs the app (the `package-app` devenv script) and `fearlezz run --release` puts `Flawlezz-<version>.zip` and the runner files on that GitHub release.
- **The version** lives in `shell/Cargo.toml`; Tauri and the engine read it from there. The engine downloads its code runner from the GitHub release of its own version.
- **Signing** uses the Apple Development identity from the `release` profile of `secretspec.toml`, the same one a developer's local builds use, so keychain access carries over between builds and releases.

## The README's pictures

The pictures and the film in the README come from the showcase look, `screen/look/showcase.look.ts`, with its scenes in `engine/src/stage/showcase.ts`. They are stills and films like any other, so a change to one shows before and after on its pull request.

- The README embeds them from the Fearlezz proof host: `https://fearlezz.seamlezz.net/showcase/gabber235/Flawlezz/playwright/<picture>` serves the picture of the newest push to `main` whose proof did not fail. A film is named with `.webp` for its extension and served as an animated WebP.
- Each picture is a `<picture>` with its dark variant as a `(prefers-color-scheme: dark)` source and its light variant as the `<img>`. `fearlezz setup showcase` prints that block for every picture and film of a check.
- A film is named after its test's title, so renaming a showcase test renames its film: update the README with it.
- A new showcase picture is a scene and a test in the showcase look, made to be looked at: real looking content, the tutor named as a learner would see it (`tutor` on the scene), and no test states.
- Each film is staged with the tools in `screen/look/film.ts`, as a video editor would cut a screen recording. A curtain keeps the film blank while the conversation before it plays, so it opens mid conversation; Fearlezz cuts the blank start. A camera zooms the page onto what the film is about. A drawn pointer shows the learner's hand, since Playwright films no cursor. Stage one thing at a time: step back before something arrives, show the control before the hand uses it, keep cause and effect in one frame, and hold long enough to read.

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
