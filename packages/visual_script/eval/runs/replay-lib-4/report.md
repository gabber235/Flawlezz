# Visual eval: replay-lib-4

- **Guide**: `guide.md`; **model**: anthropic/claude-haiku-5.5 (replayed) (OpenRouter, reasoning effort low)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 18 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame**, search included (passing): median 11.8 s, worst 22.5 s; all requests: median 11.5 s, worst 22.5 s
- **Model call** (with its search turns): median 11.3 s, worst 21.7 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 11.3 s, worst 21.7 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 5 of 20 (look -); fallback to basic parts: 15 (look -)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 8 of 11
- **Passing after one repair**: 8 of 11
- **Time to first frame**, search included (passing): median 11.9 s, worst 21.2 s; all requests: median 11.5 s, worst 21.2 s
- **Model call** (with its search turns): median 11.4 s, worst 21.0 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 11.4 s, worst 21.0 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 1 of 11 (look -); fallback to basic parts: 10 (look -)
- **Lines written** (final attempt): median 49
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no | - |  | pass | - | - | 11.4 | 979 | 495 | 253 | 286 | 13.4 | 56 |
| circuit | seen | no | - |  | pass | - | - | 12.0 | 143 | 358 | 140 | 77 | 12.7 | 52 |
| tcp-handshake | seen | no | - |  | pass | - | - | 3.1 | 86 | 10 | 129 | 15 | 3.3 | 43 |
| animal-cell | seen | no | - |  | pass | - | - | 6.5 | 371 | 11 | 238 | 28 | 7.2 | 37 |
| heart | seen | yes | - |  | pass | - | - | 9.1 | 82 | 11 | 176 | 19 | 9.4 | 62 |
| water-molecule | seen | yes | - |  | pass | - | - | 5.9 | 91 | 6 | 162 | 31 | 6.2 | 42 |
| methane-combustion | seen | no | - |  | pass | - | - | 21.7 | 113 | 398 | 209 | 21 | 22.5 | 69 |
| ww2-timeline | seen | no | - |  | pass | - | - | 3.0 | 50 | 15 | 203 | 17 | 3.3 | 39 |
| silk-road | seen | yes | - |  | fail | - | - | 10.9 | 77 | 15 | 0 | 0 | 11.0 | 47 |
| quadratic | seen | no | - |  | pass | - | - | 16.7 | 133 | 18 | 177 | 15 | 17.0 | 57 |
| pythagoras | seen | no | - |  | pass | - | - | 11.6 | 55 | 4 | 86 | 15 | 11.8 | 46 |
| two-dice | seen | no | - |  | pass | - | - | 9.4 | 81 | 300 | 189 | 19 | 10.0 | 43 |
| bubble-sort | seen | no | - |  | pass | - | - | 21.3 | 90 | 7 | 242 | 16 | 21.7 | 81 |
| bfs | seen | no | - |  | pass | - | - | 14.5 | 81 | 460 | 284 | 21 | 15.4 | 52 |
| supply-demand | seen | no | - |  | pass | - | - | 8.4 | 43 | 7 | 90 | 12 | 8.6 | 48 |
| korean-blocks | seen | yes | - |  | fail | - | - | 11.3 | 47 | 6 | 91 | 9 | 11.5 | 46 |
| sentence-tree | seen | no | - |  | pass | - | - | 11.9 | 68 | 327 | 122 | 10 | 12.5 | 55 |
| octave | seen | yes | - |  | pass | - | - | 15.0 | 41 | 5 | 85 | 17 | 15.2 | 49 |
| water-cycle | seen | no | - |  | pass | - | - | 8.2 | 43 | 7 | 91 | 16 | 8.4 | 46 |
| git-branch | seen | no | - |  | pass | - | - | 8.2 | 43 | 5 | 98 | 11 | 8.4 | 47 |
| photosynthesis | held-out | no | - |  | pass | - | - | 4.2 | 48 | 8 | 81 | 11 | 4.4 | 47 |
| eye-focus | held-out | yes | - |  | pass | - | - | 11.0 | 43 | 3 | 72 | 24 | 11.2 | 41 |
| lever | held-out | no | - |  | pass | - | - | 15.7 | 31 | 2 | 53 | 8 | 15.8 | 37 |
| dns-lookup | held-out | no | - |  | fail | - | - | 11.4 | 51 | 6 | 0 | 0 | 11.5 | 62 |
| epidemic | held-out | no | - |  | pass | - | - | 12.0 | 88 | 1134 | 177 | 15 | 13.5 | 62 |
| moon-phases | held-out | no | - |  | pass | - | - | 8.6 | 29 | 3 | 126 | 8 | 8.7 | 38 |
| binary-search | held-out | no | - |  | pass | - | - | 11.7 | 50 | 4 | 163 | 12 | 11.9 | 39 |
| french-revolution | held-out | no | - |  | pass | - | - | 9.3 | 44 | 15 | 136 | 9 | 9.5 | 49 |
| spanish-verbs | held-out | no | - |  | fail | - | - | 3.7 | 35 | 0 | 0 | 0 | 3.8 | 51 |
| doppler | held-out | no | - |  | pass | - | - | 21.0 | 63 | 15 | 82 | 10 | 21.2 | 52 |
| magellan | held-out | no | - |  | fail | - | - | 12.6 | 45 | 17 | 0 | 0 | 12.7 | 51 |

## Failures

- **silk-road**, attempt 1:
  - Step 1: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 2: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 3: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 4: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 5: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
- **korean-blocks**, attempt 1:
  - Step 1: Text "Block" and text "한" overlap by 33 x 3 units. Move one of them.
  - Step 2: Text "Block" and text "글" overlap by 33 x 3 units. Move one of them.
  - Step 3: Text "Block" and text "한글" overlap by 40 x 3 units. Move one of them.
- **dns-lookup**, attempt 1:
  - Step 7: Token "msg" travels from "ns" to "browser", but no link joins them. Add Link('ns', 'browser').
- **spanish-verbs**, attempt 1:
  - compile: CompileError: Member "id" is not defined for type Node at "n.id" (file your file)
- **magellan**, attempt 1:
  - Step 1: Two things have the id "ship"; every id in a scene must be unique.
  - Step 1: The link from "strait" to "pac" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 2: Two things have the id "ship"; every id in a scene must be unique.
  - Step 2: The link from "strait" to "pac" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 3: Two things have the id "ship"; every id in a scene must be unique.
