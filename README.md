# Flawlezz

An AI tutor that teaches like an experienced teacher. It is an installed application for Mac and phone, not a website. Learners give it material and it teaches them through short lessons with interactive visuals, remembering what they know.

**Status:** discovery is finished. The application has not been built yet. The next step is the design process: nail down how the application flows, using mocks, before building it.

## Where to look

| Read this | For |
|---|---|
| [docs/product.md](docs/product.md) | What we are making, every requirement, and the questions design must answer |
| [docs/teaching.md](docs/teaching.md) | How the tutor must teach, what the five trial lessons taught us |
| [docs/visuals.md](docs/visuals.md) | How interactive visuals must work, and the visual kit |
| [docs/application.md](docs/application.md) | Technical decisions and what the two app builds proved |
| [docs/research/](docs/research/) | Research on visuals, probing and forgetting |
| [docs/drive/learning-tool/record.yaml](docs/drive/learning-tool/record.yaml) | Archive: the full discovery log with feedback in the first learner's words |

## Reference material, not code to build on

- `experiments/starlink/`: the tutor rules (`tutor.md`), the trial lessons, the map and memory files, and the visuals from the trials.
- `spikes/visual-kit/`: the working visual kit. Useful for mocks.
- `spikes/scratchpad/`: the paused live scratch pad experiment.

The application is written from scratch. Never copy prototype code into it.

## Working in this repository

- `main` holds the current state. Work happens in a worktree, one change at a time.
- Tools go in `devenv.nix`. The OpenRouter key is declared in `secretspec.toml` and stored in 1Password.
- `data/` is ignored by git and holds a learner's local goals.
