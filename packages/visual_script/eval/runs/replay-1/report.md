# Visual eval: replay-1

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 14 of 20
- **Passing after one repair**: 14 of 20
- **Time to first frame** (passing): median 22.0 s, worst 46.9 s; all requests: median 23.7 s, worst 54.9 s
- **Model call**: median 23.0 s, worst 54.5 s
- **Lines written** (final attempt): median 63

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | - | 29.5 | 1376 | 631 | 0 | 0 | 31.5 | 93 |
| circuit | physics | pass | - | 27.5 | 464 | 543 | 341 | 490 | 29.3 | 61 |
| tcp-handshake | networking | pass | - | 16.2 | 132 | 17 | 227 | 24 | 16.6 | 57 |
| animal-cell | biology | fail | - | 14.1 | 122 | 11 | 203 | 45 | 14.4 | 37 |
| heart | biology | pass | - | 18.8 | 141 | 23 | 368 | 33 | 19.4 | 66 |
| water-molecule | chemistry | pass | - | 16.7 | 88 | 4 | 124 | 22 | 17.0 | 48 |
| methane-combustion | chemistry | pass | - | 44.6 | 117 | 946 | 181 | 76 | 45.9 | 111 |
| ww2-timeline | history | pass | - | 18.2 | 79 | 17 | 249 | 18 | 18.6 | 63 |
| silk-road | history | fail | - | 20.7 | 90 | 8 | 137 | 29 | 20.9 | 52 |
| quadratic | maths | pass | - | 45.8 | 181 | 495 | 278 | 94 | 46.9 | 95 |
| pythagoras | maths | fail | - | 54.5 | 315 | 41 | 0 | 0 | 54.9 | 87 |
| two-dice | maths | fail | - | 23.0 | 215 | 480 | 0 | 0 | 23.7 | 83 |
| bubble-sort | algorithms | pass | - | 42.1 | 266 | 17 | 664 | 22 | 43.1 | 73 |
| bfs | algorithms | pass | - | 36.5 | 196 | 39 | 356 | 16 | 37.1 | 89 |
| supply-demand | economics | pass | - | 29.2 | 113 | 21 | 145 | 102 | 29.6 | 96 |
| korean-blocks | language | pass | - | 17.2 | 141 | 3 | 139 | 49 | 17.5 | 50 |
| sentence-tree | language | pass | - | 20.5 | 95 | 9 | 157 | 20 | 20.7 | 61 |
| octave | music | fail | - | 24.2 | 96 | 49 | 0 | 0 | 24.4 | 59 |
| water-cycle | geography | pass | - | 15.1 | 137 | 4 | 131 | 14 | 15.4 | 49 |
| git-branch | software tools | pass | - | 21.8 | 68 | 4 | 100 | 10 | 22.0 | 48 |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Launch" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **animal-cell**, attempt 1:
  - Step 1: Text "Nucleus" has a contrast of 3.7:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "Nucleus" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **silk-road**, attempt 1:
  - Step 2: Text "camel" has a contrast of 1.6:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **pythagoras**, attempt 1:
  - Step 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 2: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 3: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 1 with a = 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 2 with a = 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
- **two-dice**, attempt 1:
  - Step 1: Things "c14" and "c24" overlap. Move them further apart (their "at" values are too close).
  - Step 7: Things "c14" and "c24" overlap. Move them further apart (their "at" values are too close).
- **octave**, attempt 1:
  - Step 3: The label "In phase" of dot "sync0" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
