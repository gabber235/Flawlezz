# Visual eval: after-3

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 17 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame** (passing): median 19.8 s, worst 37.4 s; all requests: median 21.3 s, worst 37.4 s
- **Model call**: median 15.8 s, worst 36.8 s
- **Lines written** (final attempt): median 53

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | fail | 15.8 + 9.9 | 1503 + 268 | 736 + 538 | 0 + 0 | 0 + 0 | 28.8 | 61 / 60 |
| circuit | physics | pass | - | 15.8 | 125 | 410 | 187 | 65 | 16.6 | 51 |
| tcp-handshake | networking | pass | - | 10.2 | 83 | 15 | 104 | 13 | 10.4 | 43 |
| animal-cell | biology | pass | - | 11.9 | 105 | 9 | 155 | 44 | 12.2 | 36 |
| heart | biology | pass | - | 12.2 | 59 | 19 | 162 | 19 | 12.4 | 53 |
| water-molecule | chemistry | pass | - | 13.9 | 55 | 6 | 93 | 22 | 14.1 | 46 |
| methane-combustion | chemistry | pass | - | 29.1 | 118 | 354 | 75 | 13 | 29.7 | 83 |
| ww2-timeline | history | pass | - | 11.5 | 70 | 14 | 155 | 13 | 11.8 | 54 |
| silk-road | history | pass | - | 21.4 | 63 | 7 | 122 | 14 | 21.6 | 44 |
| quadratic | maths | pass | - | 36.8 | 106 | 379 | 113 | 34 | 37.4 | 73 |
| pythagoras | maths | pass | - | 30.2 | 79 | 13 | 98 | 37 | 30.5 | 57 |
| two-dice | maths | pass | - | 20.6 | 97 | 404 | 587 | 84 | 21.8 | 53 |
| bubble-sort | algorithms | pass | - | 35.6 | 172 | 759 | 27 | 12 | 36.5 | 70 |
| bfs | algorithms | pass | - | 19.1 | 82 | 401 | 166 | 23 | 19.8 | 69 |
| supply-demand | economics | pass | - | 20.7 | 81 | 442 | 98 | 10 | 21.3 | 62 |
| korean-blocks | language | fail | pass | 17.8 + 9.7 | 65 + 53 | 4 + 2 | 63 + 67 | 7 + 9 | 27.7 | 44 / 46 |
| sentence-tree | language | pass | - | 19.2 | 64 | 7 | 69 | 9 | 19.4 | 49 |
| octave | music | fail | fail | 14.7 + 8.0 | 63 + 47 | 31 + 22 | 88 + 0 | 11 + 0 | 22.9 | 49 / 49 |
| water-cycle | geography | pass | - | 12.1 | 52 | 5 | 87 | 11 | 12.3 | 41 |
| git-branch | software tools | pass | - | 12.5 | 64 | 4 | 74 | 12 | 12.7 | 40 |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **projectile**, attempt 2:
  - Step 1: frame threw: frame: dart_eval runtime exception: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast. #0      frame (your file) (guest) #0      Guard.tick (package:visual_script/src/guard.dart:49:7) #1      VisualPlugin.configureForRuntime.<anonymous closure> (package:visual_script/src/bridge.dart:739:36) #2      TypedRuntimeInterop.invokeTypedExternal (package:dart_eval/src/eval/runtime/typed_interop_runtime.dart:1699:26) #3      TypedInterop.invokeExternal (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:266:31) #4      T...
  - Step 2: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 3: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 1 with angle = 10: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 2 with angle = 10: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
- **korean-blocks**, attempt 1:
  - Step 2: Text "한" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "글" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
- **octave**, attempt 1:
  - Step 1: Text "Frequency of second note" and text "880 Hz" overlap by 18 x 16 units. Move one of them.
- **octave**, attempt 2:
  - Step 3: The label "Second note" of line "second" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
