# Visual eval: img-off

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, text only), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 0 of 2
- **Passing after one repair**: 0 of 2
- **Time to first frame**, search included (passing): median 0.0 s, worst - s; all requests: median 23.9 s, worst 23.9 s
- **Model call** (with its search turns): median 23.4 s, worst 23.4 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 2 of 2, used in 2 of those; 335 ms median, 335 ms worst
- **Search**: 0 of 2 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 2 (look -); fallback to basic parts: 0 (look -)
- **Lines written** (final attempt): median 62
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 3 of 4
- **Passing after one repair**: 3 of 4
- **Time to first frame**, search included (passing): median 21.8 s, worst 32.0 s; all requests: median 30.2 s, worst 32.0 s
- **Model call** (with its search turns): median 29.7 s, worst 31.6 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 2 of 4, used in 2 of those; 60 ms median, 120 ms worst
- **Search**: 0 of 4 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 4 (look -); fallback to basic parts: 2 (look -)
- **Lines written** (final attempt): median 67
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| heart | seen | yes | human-heart 0.54 (335 ms) |  | fail | - | - | 19.8 | 878 | 504 | 0 | 0 | 21.5 | 62 |
| octave | seen | yes | tuning-fork 0.42, acoustic-guitar 0.37 (50 ms) |  | fail | - | - | 23.4 | 219 | 239 | 0 | 0 | 23.9 | 51 |
| eye-focus | held-out | yes | human-eye 0.62 (120 ms) |  | pass | - | - | 31.6 | 76 | 6 | 176 | 39 | 32.0 | 67 |
| lever | held-out | yes | balance-scale 0.45, piano-key-action 0.41, pendulum-clock-movement 0.38 (56 ms) |  | pass | - | - | 21.5 | 65 | 8 | 130 | 42 | 21.8 | 44 |
| binary-search | held-out | no |  (50 ms) |  | pass | - | - | 12.7 | 199 | 542 | 222 | 40 | 13.7 | 53 |
| magellan | held-out | no |  (60 ms) |  | fail | - | - | 29.7 | 75 | 348 | 0 | 0 | 30.2 | 70 |

## Failures

- **heart**, attempt 1:
  - Step 1: The label "to lungs" of the link from "h.lungArteryRight" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "to lungs" of the link from "h.lungArteryRight" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "to lungs" of the link from "h.lungArteryRight" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "to lungs" of the link from "h.lungArteryRight" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "from lungs" of the link from "lungs" to "h.lungVeins" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **octave**, attempt 1:
  - Step 1: Things "lo" and "hi" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "lo" and "hi" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "lo" and "hi" overlap. Move them further apart (their "at" values are too close).
- **magellan**, attempt 1:
  - Step 4: The link from "strait" to "philippines" runs through "cape". Move "cape" off the line between them, or bend the link.
  - Step 5: The link from "strait" to "philippines" runs through "cape". Move "cape" off the line between them, or bend the link.
  - Step 6: The link from "strait" to "philippines" runs through "cape". Move "cape" off the line between them, or bend the link.
  - Step 6: The link from "cape" to "spain" runs through "brazil". Move "brazil" off the line between them, or bend the link.
  - Step 6: The label "Indian Ocean" of the link from "philippines" to "cape" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
