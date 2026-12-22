# Visual eval: replay-4

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 17 of 20
- **Passing after one repair**: 17 of 20
- **Time to first frame** (passing): median 16.5 s, worst 37.5 s; all requests: median 18.1 s, worst 37.5 s
- **Model call**: median 17.8 s, worst 36.8 s
- **Lines written** (final attempt): median 53

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | - | 15.8 | 970 | 443 | 0 | 0 | 17.2 | 61 |
| circuit | physics | pass | - | 15.8 | 139 | 334 | 198 | 32 | 16.5 | 51 |
| tcp-handshake | networking | pass | - | 10.2 | 122 | 7 | 121 | 14 | 10.4 | 43 |
| animal-cell | biology | pass | - | 11.9 | 228 | 10 | 165 | 14 | 12.3 | 36 |
| heart | biology | pass | - | 12.2 | 188 | 17 | 185 | 18 | 12.6 | 53 |
| water-molecule | chemistry | pass | - | 13.9 | 136 | 7 | 91 | 14 | 14.2 | 46 |
| methane-combustion | chemistry | pass | - | 29.1 | 89 | 260 | 68 | 10 | 29.5 | 83 |
| ww2-timeline | history | pass | - | 11.5 | 67 | 9 | 175 | 13 | 11.8 | 54 |
| silk-road | history | pass | - | 21.4 | 102 | 8 | 128 | 15 | 21.6 | 44 |
| quadratic | maths | pass | - | 36.8 | 103 | 362 | 165 | 22 | 37.5 | 73 |
| pythagoras | maths | pass | - | 30.2 | 69 | 12 | 140 | 41 | 30.5 | 57 |
| two-dice | maths | pass | - | 20.6 | 106 | 360 | 582 | 60 | 21.8 | 53 |
| bubble-sort | algorithms | pass | - | 35.6 | 184 | 841 | 45 | 16 | 36.6 | 70 |
| bfs | algorithms | fail | - | 19.1 | 130 | 469 | 0 | 0 | 19.7 | 69 |
| supply-demand | economics | pass | - | 20.7 | 253 | 493 | 146 | 41 | 21.6 | 62 |
| korean-blocks | language | fail | - | 17.8 | 135 | 47 | 106 | 14 | 18.1 | 44 |
| sentence-tree | language | pass | - | 19.2 | 76 | 6 | 71 | 7 | 19.4 | 49 |
| octave | music | pass | - | 14.7 | 287 | 22 | 96 | 16 | 15.1 | 49 |
| water-cycle | geography | pass | - | 12.1 | 71 | 10 | 107 | 29 | 12.3 | 41 |
| git-branch | software tools | pass | - | 12.5 | 72 | 4 | 93 | 13 | 12.7 | 40 |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **bfs**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast. #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      Guard.tick (package:visual_script/src/guard.dart:49:7) #1      VisualPlugin.configureForRuntime.<anonymous closure> (package:visual_script/src/bridge.dart:739:36) #2      TypedRuntimeInterop.invokeTypedExternal (package:dart_eval/src/eval/runtime/typed_interop_runtime.dart:1699:26) #3      TypedInterop.invokeExternal (package:dart_eval/src/eval/ru...
  - Step 2: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 3: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 4: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 5: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
- **korean-blocks**, attempt 1:
  - Step 2: Text "한" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "글" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
