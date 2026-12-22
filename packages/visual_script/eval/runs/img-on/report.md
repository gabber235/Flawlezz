# Visual eval: img-on

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 0 of 2
- **Passing after one repair**: 0 of 2
- **Time to first frame**, search included (passing): median 0.0 s, worst - s; all requests: median 24.0 s, worst 24.0 s
- **Model call** (with its search turns): median 23.5 s, worst 23.5 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 2 of 2, used in 2 of those; 124 ms median, 124 ms worst
- **Search**: 0 of 2 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 2 (look -); fallback to basic parts: 0 (look -)
- **Lines written** (final attempt): median 59
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 3 of 4
- **Passing after one repair**: 3 of 4
- **Time to first frame**, search included (passing): median 21.2 s, worst 22.1 s; all requests: median 22.1 s, worst 46.2 s
- **Model call** (with its search turns): median 21.8 s, worst 45.7 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 2 of 4, used in 1 of those; 52 ms median, 116 ms worst
- **Search**: 0 of 4 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 1 of 4 (look -); fallback to basic parts: 3 (look -)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| heart | seen | yes | human-heart 0.54 (43 ms) |  | fail | - | - | 19.9 | 784 | 412 | 0 | 0 | 21.2 | 59 |
| octave | seen | yes | tuning-fork 0.42, acoustic-guitar 0.37 (124 ms) |  | fail | - | - | 23.5 | 204 | 142 | 0 | 0 | 24.0 | 50 |
| eye-focus | held-out | yes | human-eye 0.62 (116 ms) |  | pass | - | - | 21.8 | 77 | 5 | 103 | 49 | 22.1 | 43 |
| lever | held-out | no | balance-scale 0.45, piano-key-action 0.41, pendulum-clock-movement 0.38 (50 ms) |  | pass | - | - | 20.3 | 87 | 392 | 206 | 164 | 21.2 | 48 |
| binary-search | held-out | no |  (41 ms) |  | pass | - | - | 12.5 | 81 | 340 | 101 | 22 | 13.1 | 37 |
| magellan | held-out | no |  (52 ms) |  | fail | - | - | 45.7 | 90 | 379 | 0 | 0 | 46.2 | 68 |

## Failures

- **heart**, attempt 1:
  - Step 1: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **octave**, attempt 1:
  - Step 1: The label "880 Hz" of line "octave" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Tuning fork" of subject "t" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "880 Hz" of line "octave" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Tuning fork" of subject "t" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 1:
  - Step 1: The link from "ph" to "cape" runs through "guam". Move "guam" off the line between them, or bend the link.
  - Step 2: The link from "ph" to "cape" runs through "guam". Move "guam" off the line between them, or bend the link.
  - Step 3: The link from "ph" to "cape" runs through "guam". Move "guam" off the line between them, or bend the link.
  - Step 4: The link from "ph" to "cape" runs through "guam". Move "guam" off the line between them, or bend the link.
  - Step 5: The link from "ph" to "cape" runs through "guam". Move "guam" off the line between them, or bend the link.
