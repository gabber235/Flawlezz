# Visual eval: replay-lib-3-hedge

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (OpenRouter, reasoning effort low)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 18 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame**, search included (passing): median 17.5 s, worst 28.3 s; all requests: median 17.5 s, worst 28.3 s
- **Model call** (with its search turns): median 17.1 s, worst 28.0 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 17.1 s, worst 28.0 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 6 of 20 (look -); fallback to basic parts: 14 (look -)
- **Lines written** (final attempt): median 49
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 8 of 11
- **Passing after one repair**: 8 of 11
- **Time to first frame**, search included (passing): median 17.5 s, worst 19.6 s; all requests: median 17.5 s, worst 27.9 s
- **Model call** (with its search turns): median 17.1 s, worst 27.8 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 17.1 s, worst 27.8 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 11 (look -); fallback to basic parts: 9 (look -)
- **Lines written** (final attempt): median 49
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no | - |  | pass | - | - | 19.7 | 825 | 162 | 220 | 315 | 21.2 | 50 |
| circuit | seen | no | - |  | pass | - | - | 15.4 | 135 | 373 | 221 | 69 | 16.2 | 50 |
| tcp-handshake | seen | no | - |  | pass | - | - | 11.0 | 134 | 7 | 183 | 22 | 11.4 | 44 |
| animal-cell | seen | no | - |  | pass | - | - | 11.0 | 126 | 32 | 253 | 17 | 11.4 | 28 |
| heart | seen | yes | - |  | pass | - | - | 17.1 | 109 | 330 | 244 | 14 | 17.8 | 61 |
| water-molecule | seen | yes | - |  | pass | - | - | 9.5 | 37 | 22 | 137 | 10 | 9.7 | 38 |
| methane-combustion | seen | no | - |  | pass | - | - | 28.0 | 106 | 19 | 154 | 11 | 28.3 | 62 |
| ww2-timeline | seen | no | - |  | pass | - | - | 13.2 | 66 | 9 | 187 | 11 | 13.5 | 49 |
| silk-road | seen | yes | - |  | pass | - | - | 20.5 | 36 | 28 | 162 | 10 | 20.7 | 42 |
| quadratic | seen | no | - |  | pass | - | - | 23.2 | 103 | 19 | 137 | 14 | 23.4 | 53 |
| pythagoras | seen | no | - |  | fail | - | - | 19.8 | 61 | 11 | 128 | 31 | 20.0 | 62 |
| two-dice | seen | no | - |  | pass | - | - | 11.6 | 66 | 11 | 190 | 13 | 11.9 | 48 |
| bubble-sort | seen | no | - |  | pass | - | - | 22.7 | 59 | 5 | 236 | 17 | 23.0 | 79 |
| bfs | seen | yes | - |  | pass | - | - | 22.8 | 64 | 11 | 212 | 13 | 23.1 | 66 |
| supply-demand | seen | no | - |  | pass | - | - | 18.2 | 95 | 395 | 131 | 12 | 18.8 | 53 |
| korean-blocks | seen | yes | - |  | pass | - | - | 17.0 | 101 | 7 | 146 | 10 | 17.3 | 44 |
| sentence-tree | seen | no | - |  | pass | - | - | 17.3 | 72 | 10 | 139 | 12 | 17.5 | 42 |
| octave | seen | yes | - |  | pass | - | - | 15.6 | 52 | 4 | 99 | 13 | 15.8 | 32 |
| water-cycle | seen | no | - |  | pass | - | - | 11.9 | 167 | 15 | 243 | 21 | 12.3 | 44 |
| git-branch | seen | no | - |  | fail | - | - | 11.7 | 295 | 26 | 0 | 0 | 12.0 | 42 |
| photosynthesis | held-out | no | - |  | pass | - | - | 14.3 | 142 | 34 | 445 | 27 | 15.0 | 43 |
| eye-focus | held-out | yes | - |  | pass | - | - | 18.4 | 122 | 7 | 113 | 24 | 18.7 | 32 |
| lever | held-out | no | - |  | fail | - | - | 27.8 | 81 | 5 | 0 | 0 | 27.9 | 53 |
| dns-lookup | held-out | no | - |  | pass | - | - | 17.1 | 66 | 31 | 239 | 9 | 17.5 | 58 |
| epidemic | held-out | no | - |  | pass | - | - | 18.0 | 47 | 75 | 146 | 14 | 18.2 | 72 |
| moon-phases | held-out | no | - |  | fail | - | - | 12.5 | 29 | 2 | 0 | 0 | 12.6 | 35 |
| binary-search | held-out | no | - |  | pass | - | - | 16.3 | 60 | 3 | 112 | 7 | 16.5 | 49 |
| french-revolution | held-out | no | - |  | pass | - | - | 16.8 | 29 | 11 | 137 | 7 | 16.9 | 47 |
| spanish-verbs | held-out | no | - |  | pass | - | - | 14.7 | 31 | 6 | 166 | 16 | 15.0 | 53 |
| doppler | held-out | yes | - |  | pass | - | - | 19.5 | 34 | 4 | 59 | 6 | 19.6 | 50 |
| magellan | held-out | no | - |  | fail | - | - | 27.5 | 41 | 12 | 0 | 0 | 27.6 | 49 |

## Failures

- **pythagoras**, attempt 1:
  - Step 2: Text "C" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **git-branch**, attempt 1:
  - Step 3: Things "m2" and "f1" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "m3" and "f2" overlap. Move them further apart (their "at" values are too close).
- **lever**, attempt 1:
  - Step 1: The scene has 5 values; show at most 4.
  - Step 2: The scene has 5 values; show at most 4.
  - Step 3: The scene has 5 values; show at most 4.
  - Step 1 with load = 100: The scene has 5 values; show at most 4.
  - Step 2 with load = 100: The scene has 5 values; show at most 4.
- **moon-phases**, attempt 1:
  - Step 1: Value "Seen from Earth" "Dark: the lit side faces away from us" has 37 characters; keep it to 24 or shorten it.
- **magellan**, attempt 1:
  - Step 1: The link from "cape" to "sev" runs through "rio". Move "rio" off the line between them, or bend the link.
  - Step 2: The link from "rio" to "str" runs through "fleet". Move "fleet" off the line between them, or bend the link.
  - Step 3: The link from "cape" to "sev" runs through "rio". Move "rio" off the line between them, or bend the link.
  - Step 3: The link from "cape" to "sev" runs through "fleet". Move "fleet" off the line between them, or bend the link.
  - Step 5: The link from "cape" to "sev" runs through "rio". Move "rio" off the line between them, or bend the link.
