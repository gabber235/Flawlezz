# Visual eval: after-2

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 15 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame** (passing): median 19.6 s, worst 36.8 s; all requests: median 20.7 s, worst 36.8 s
- **Model call**: median 15.2 s, worst 36.1 s
- **Lines written** (final attempt): median 49

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 15.5 | 2740 | 1182 | 619 | 1115 | 21.2 | 68 |
| circuit | physics | pass | - | 17.6 | 540 | 811 | 433 | 191 | 19.6 | 44 |
| tcp-handshake | networking | fail | pass | 11.3 + 7.1 | 270 + 599 | 1024 + 23 | 0 + 833 | 0 + 276 | 21.4 | 44 / 44 |
| animal-cell | biology | fail | pass | 13.5 + 6.7 | 141 + 88 | 11 + 7 | 0 + 190 | 0 + 32 | 20.7 | 38 / 38 |
| heart | biology | fail | fail | 14.5 + 8.0 | 98 + 87 | 428 + 15 | 0 + 0 | 0 + 0 | 23.1 | 69 / 69 |
| water-molecule | chemistry | pass | - | 15.6 | 77 | 4 | 85 | 13 | 15.8 | 39 |
| methane-combustion | chemistry | pass | - | 23.8 | 365 | 12 | 133 | 20 | 24.4 | 67 |
| ww2-timeline | history | pass | - | 13.9 | 114 | 22 | 438 | 31 | 14.5 | 41 |
| silk-road | history | pass | - | 15.7 | 46 | 293 | 130 | 11 | 16.1 | 49 |
| quadratic | maths | pass | - | 36.1 | 74 | 431 | 102 | 63 | 36.8 | 66 |
| pythagoras | maths | fail | fail | 24.3 + 9.6 | 62 + 71 | 16 + 6 | 271 + 90 | 122 + 29 | 34.6 | 48 / 49 |
| two-dice | maths | pass | - | 14.2 | 95 | 47 | 456 | 25 | 14.8 | 57 |
| bubble-sort | algorithms | pass | - | 32.9 | 104 | 695 | 429 | 13 | 34.1 | 57 |
| bfs | algorithms | pass | - | 32.9 | 190 | 552 | 224 | 49 | 33.9 | 84 |
| supply-demand | economics | pass | - | 16.8 | 76 | 13 | 97 | 27 | 17.0 | 55 |
| korean-blocks | language | pass | - | 15.2 | 76 | 6 | 76 | 11 | 15.4 | 47 |
| sentence-tree | language | pass | - | 14.1 | 72 | 9 | 76 | 13 | 14.3 | 52 |
| octave | music | fail | pass | 17.0 + 8.4 | 51 + 46 | 32 + 9 | 0 + 62 | 0 + 11 | 25.6 | 44 / 43 |
| water-cycle | geography | pass | - | 10.2 | 42 | 4 | 70 | 9 | 10.3 | 39 |
| git-branch | software tools | pass | - | 15.2 | 50 | 3 | 90 | 9 | 15.4 | 46 |

## Failures

- **tcp-handshake**, attempt 1:
  - Step 3: Token label "SYN-ACK" has 7 characters; keep it to 6 or shorten it.
- **animal-cell**, attempt 1:
  - Step 4: The label "vesicles" of the link from "er" to "golgi" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **heart**, attempt 1:
  - Step 1: The label "tricuspid" of the link from "ra" to "rv" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "tricuspid" of the link from "ra" to "rv" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "tricuspid" of the link from "ra" to "rv" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "tricuspid" of the link from "ra" to "rv" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "tricuspid" of the link from "ra" to "rv" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **heart**, attempt 2:
  - Step 1: The label "pulmonary artery" of the link from "rv" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "pulmonary veins" of the link from "lungs" to "la" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "pulmonary artery" of the link from "rv" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "pulmonary veins" of the link from "lungs" to "la" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "pulmonary artery" of the link from "rv" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **pythagoras**, attempt 1:
  - Step 2: Text "b²" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **pythagoras**, attempt 2:
  - Step 2: Text "b²" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **octave**, attempt 1:
  - Step 2: The label "880 Hz" of line "octave" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
