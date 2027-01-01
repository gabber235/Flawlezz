# Contributing

How to build Flawlezz, how a change is proven, and where things live. The [README](README.md) introduces the current app.

## Start

Everything comes from [devenv](https://devenv.sh): the toolchains, the scripts and Fearlezz. On a Mac, Flutter comes from your own installation.

```sh
devenv shell          # once per checkout; later shells reuse the build
flutter pub get       # the Dart workspace: app, Widgetbook and packages
fearlezz run          # proves the work in progress (see Testing)
```

Run the [app](app/README.md) against a [backend](backend/README.md) deployment, local or on Convex Cloud.

## Folders

| Folder        | What it is                                                                                          |
| ------------- | --------------------------------------------------------------------------------------------------- |
| `app/`        | The Flutter app for iOS, macOS, Windows and Linux. `app/ui` holds its screens, free of any backend. |
| `backend/`    | The Convex backend: sign in, model keys, the tutor, its memory, logs and the MCP server.            |
| `widgetbook/` | Every screen and component on its own, in both themes and several sizes.                            |
| `packages/`   | The visual kit and the scripts that let a model compose scenes with it.                             |

## Testing

[Fearlezz](https://github.com/fearlezz-dev/fearlezz) proves each change with the checks in `fearlezz.toml`. Its skill in `.claude/skills/fearlezz` explains the loop. A second workflow covers the Flutter workspace.

| Check                               | What it proves                                                             |
| ----------------------------------- | -------------------------------------------------------------------------- |
| `tsc`, `biome-lint`, `biome-format` | Types, lints and formatting of the TypeScript                              |
| `bun-test`                          | The backend tests, and which changed lines no test ran                     |
| `commits`                           | Conventional Commit titles                                                 |
| `gitleaks`, `settings`              | No secrets in the change, and tool settings match `fearlezz.toml`          |
| `backend` (`checks.yml`)            | The backend's types and tests on a plain runner                            |
| `flutter` (`checks.yml`)            | Analysis and tests of every member of the Dart workspace, goldens included |

- **No real model in any test.** Tests use a scripted tutor, so they are fast and the same every run. `backend/eval` plays paid lessons and runs by hand only.
- **The app against a real backend:** [app/README.md](app/README.md) has an opt-in test that starts its own local Convex.
- **A bug fix comes with a test** that fails without the fix. Fearlezz runs a `fix:` change's tests on the base commit to show it.
- **CI** runs both workflows on every pull request and push to `main`, on GitHub-hosted Linux runners. The [Fearlezz proof host](https://fearlezz.seamlezz.com) shows each proof; an admin accepts a weakening there.

## Commits

Commit and pull request titles are [Conventional Commits](https://www.conventionalcommits.org), such as `feat: the tutor reads PDFs`. [Releases and updates](app/README.md#releases-and-updates) explains how a version reaches people.

## Where to look

For product work, read the product and teaching guides first. When a decision changes, replace the previous guidance in the relevant guide and check the other entry points for contradictions. Keep unresolved proposals marked as open. Keep test results dated and preserve the conditions under which they were measured.

| Read this                                        | For                                                            |
| ------------------------------------------------ | -------------------------------------------------------------- |
| [docs/product.md](docs/product.md)               | Current product decisions, scope and open design questions     |
| [docs/teaching.md](docs/teaching.md)             | Lesson behavior, RTTI, voice handover, evidence and closure    |
| [docs/rewrite/README.md](docs/rewrite/README.md) | Engineering roadmap, implementation gaps and prototype results |
| [docs/rewrite/status.md](docs/rewrite/status.md) | Dated verification results and blockers for the milestone      |
| [docs/research/](docs/research/)                 | Research on visuals, probing and forgetting                    |

## The first app

The Mac and iPhone app (Tauri, a Bun engine and a React screen) was last released as [v0.3.1](https://github.com/gabber235/Flawlezz/tree/v0.3.1). Its code and [original product brief](https://github.com/gabber235/Flawlezz/blob/v0.3.1/docs/product.md) live at that tag. `docs/application.md`, `docs/visuals.md`, `docs/voice-contract.md` and `docs/drive/` describe it. Treat those records as history.

`experiments/` and `spikes/` are reference material. Never copy prototype code from them.

## Working in this repository

- `main` holds the current state. Work happens in a worktree, one change at a time, and lands through a pull request once Fearlezz says it is ready to merge.
- Tools, scripts and services go in `devenv.nix`; secrets in SecretSpec (`secretspec.toml`), never in a file.
- Prose and reference material (`*.md`, `docs/`, `experiments/`, `spikes/`) need no proof, so an edit to them alone runs no check.
