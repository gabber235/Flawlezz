# Visual eval: replay-lib-4-nofix

- **Guide**: `guide.md`; **model**: anthropic/claude-haiku-5.5 (replayed) (OpenRouter, reasoning effort low)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 14 of 20
- **Passing after one repair**: 14 of 20
- **Time to first frame**, search included (passing): median 11.8 s, worst 22.5 s; all requests: median 11.5 s, worst 22.5 s
- **Model call** (with its search turns): median 11.3 s, worst 21.7 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 11.3 s, worst 21.7 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 5 of 20 (look -); fallback to basic parts: 15 (look -)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 4 of 11
- **Passing after one repair**: 4 of 11
- **Time to first frame**, search included (passing): median 13.5 s, worst 21.2 s; all requests: median 11.5 s, worst 21.2 s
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
| projectile | seen | no | - |  | fail | - | - | 11.4 | 970 | 452 | 0 | 0 | 12.9 | 56 |
| circuit | seen | no | - |  | fail | - | - | 12.0 | 174 | 348 | 234 | 74 | 12.8 | 52 |
| tcp-handshake | seen | no | - |  | pass | - | - | 3.1 | 74 | 7 | 129 | 17 | 3.3 | 43 |
| animal-cell | seen | no | - |  | pass | - | - | 6.5 | 94 | 10 | 261 | 28 | 6.9 | 37 |
| heart | seen | yes | - |  | pass | - | - | 9.1 | 381 | 11 | 264 | 36 | 9.8 | 62 |
| water-molecule | seen | yes | - |  | pass | - | - | 5.9 | 62 | 23 | 192 | 15 | 6.2 | 42 |
| methane-combustion | seen | no | - |  | pass | - | - | 21.7 | 105 | 432 | 169 | 30 | 22.5 | 69 |
| ww2-timeline | seen | no | - |  | pass | - | - | 3.0 | 88 | 14 | 232 | 18 | 3.4 | 39 |
| silk-road | seen | yes | - |  | fail | - | - | 10.9 | 71 | 30 | 0 | 0 | 11.0 | 47 |
| quadratic | seen | no | - |  | pass | - | - | 16.7 | 178 | 52 | 134 | 26 | 17.1 | 57 |
| pythagoras | seen | no | - |  | pass | - | - | 11.6 | 72 | 6 | 100 | 19 | 11.8 | 46 |
| two-dice | seen | no | - |  | pass | - | - | 9.4 | 69 | 365 | 249 | 13 | 10.1 | 43 |
| bubble-sort | seen | no | - |  | pass | - | - | 21.3 | 231 | 29 | 544 | 68 | 22.2 | 81 |
| bfs | seen | no | - |  | pass | - | - | 14.5 | 315 | 912 | 526 | 20 | 16.3 | 52 |
| supply-demand | seen | no | - |  | pass | - | - | 8.4 | 117 | 5 | 123 | 19 | 8.7 | 48 |
| korean-blocks | seen | yes | - |  | fail | - | - | 11.3 | 95 | 7 | 89 | 13 | 11.5 | 46 |
| sentence-tree | seen | no | - |  | pass | - | - | 11.9 | 68 | 332 | 98 | 14 | 12.4 | 55 |
| octave | seen | yes | - |  | pass | - | - | 15.0 | 45 | 5 | 91 | 15 | 15.2 | 49 |
| water-cycle | seen | no | - |  | fail | - | - | 8.2 | 43 | 10 | 0 | 0 | 8.3 | 46 |
| git-branch | seen | no | - |  | fail | - | - | 8.2 | 75 | 5 | 102 | 9 | 8.4 | 47 |
| photosynthesis | held-out | no | - |  | fail | - | - | 4.2 | 63 | 7 | 0 | 0 | 4.3 | 47 |
| eye-focus | held-out | yes | - |  | pass | - | - | 11.0 | 67 | 3 | 73 | 24 | 11.2 | 41 |
| lever | held-out | no | - |  | fail | - | - | 15.7 | 28 | 12 | 0 | 0 | 15.8 | 37 |
| dns-lookup | held-out | no | - |  | fail | - | - | 11.4 | 80 | 6 | 0 | 0 | 11.5 | 62 |
| epidemic | held-out | no | - |  | pass | - | - | 12.0 | 88 | 1126 | 181 | 18 | 13.5 | 62 |
| moon-phases | held-out | no | - |  | fail | - | - | 8.6 | 28 | 3 | 0 | 0 | 8.6 | 38 |
| binary-search | held-out | no | - |  | pass | - | - | 11.7 | 75 | 5 | 154 | 11 | 11.9 | 39 |
| french-revolution | held-out | no | - |  | fail | - | - | 9.3 | 38 | 6 | 0 | 0 | 9.4 | 49 |
| spanish-verbs | held-out | no | - |  | fail | - | - | 3.7 | 70 | 0 | 0 | 0 | 3.8 | 51 |
| doppler | held-out | no | - |  | pass | - | - | 21.0 | 48 | 15 | 94 | 10 | 21.2 | 52 |
| magellan | held-out | no | - |  | fail | - | - | 12.6 | 41 | 5 | 0 | 0 | 12.6 | 51 |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **circuit**, attempt 1:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **silk-road**, attempt 1:
  - Step 1: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 1: The link from "baghdad" to "constantinople" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 2: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 2: The link from "baghdad" to "constantinople" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 3: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
- **korean-blocks**, attempt 1:
  - Step 1: Text "Block" and text "한" overlap by 33 x 7 units. Move one of them.
  - Step 2: Text "Block" and text "글" overlap by 33 x 7 units. Move one of them.
  - Step 3: Text "Block" and text "한글" overlap by 40 x 7 units. Move one of them.
- **water-cycle**, attempt 1:
  - Step 1: The label "river" of the link from "mount" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "river" of the link from "mount" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "river" of the link from "mount" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "river" of the link from "mount" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **git-branch**, attempt 1:
  - Step 4: Text "C4" and text "merge" overlap by 19 x 3 units. Move one of them.
- **photosynthesis**, attempt 1:
  - Step 1: Things "leaf" and "roots" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "leaf" and "roots" overlap. Move them further apart (their "at" values are too close).
  - Step 2: The label "water" of the link from "roots" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: Things "leaf" and "roots" overlap. Move them further apart (their "at" values are too close).
  - Step 3: The label "water" of the link from "roots" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **lever**, attempt 1:
  - Step 1: The link from "load" to "effort" runs through "fulcrum". Move "fulcrum" off the line between them, or bend the link.
  - Step 2: The link from "load" to "effort" runs through "fulcrum". Move "fulcrum" off the line between them, or bend the link.
- **dns-lookup**, attempt 1:
  - Step 1: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **moon-phases**, attempt 1:
  - Step 1: The link from "sun" to "earth" runs through "moon". Move "moon" off the line between them, or bend the link.
  - Step 3: The link from "earth" to "view" runs through "moon". Move "moon" off the line between them, or bend the link.
- **french-revolution**, attempt 1:
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Terror" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **spanish-verbs**, attempt 1:
  - compile: CompileError: Member "id" is not defined for type Node at "n.id" (file your file)
- **magellan**, attempt 1:
  - Step 1: Two things have the id "ship"; every id in a scene must be unique.
  - Step 1: The link from "brazil" to "strait" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 1: The link from "strait" to "pac" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 1: The link from "cape" to "spain" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 1: The link from "cape" to "spain" runs through "ship". Move "ship" off the line between them, or bend the link.
