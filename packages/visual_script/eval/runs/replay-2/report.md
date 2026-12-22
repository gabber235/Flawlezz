# Visual eval: replay-2

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 17 of 20
- **Passing after one repair**: 17 of 20
- **Time to first frame** (passing): median 20.9 s, worst 45.7 s; all requests: median 24.2 s, worst 55.0 s
- **Model call**: median 23.0 s, worst 54.5 s
- **Lines written** (final attempt): median 63

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 29.5 | 1127 | 511 | 353 | 958 | 32.5 | 93 |
| circuit | physics | pass | - | 27.5 | 164 | 510 | 142 | 43 | 28.3 | 61 |
| tcp-handshake | networking | pass | - | 16.2 | 86 | 5 | 129 | 24 | 16.4 | 57 |
| animal-cell | biology | pass | - | 14.1 | 162 | 8 | 168 | 18 | 14.4 | 37 |
| heart | biology | pass | - | 18.8 | 89 | 15 | 272 | 20 | 19.2 | 66 |
| water-molecule | chemistry | pass | - | 16.7 | 71 | 4 | 84 | 19 | 16.9 | 48 |
| methane-combustion | chemistry | pass | - | 44.6 | 116 | 870 | 129 | 22 | 45.7 | 111 |
| ww2-timeline | history | pass | - | 18.2 | 80 | 14 | 273 | 29 | 18.6 | 63 |
| silk-road | history | pass | - | 20.7 | 63 | 10 | 152 | 14 | 20.9 | 52 |
| quadratic | maths | fail | - | 45.8 | 167 | 406 | 0 | 0 | 46.4 | 95 |
| pythagoras | maths | fail | - | 54.5 | 491 | 39 | 0 | 0 | 55.0 | 87 |
| two-dice | maths | pass | - | 23.0 | 153 | 188 | 784 | 26 | 24.2 | 83 |
| bubble-sort | algorithms | pass | - | 42.1 | 189 | 461 | 422 | 25 | 43.2 | 73 |
| bfs | algorithms | pass | - | 36.5 | 142 | 415 | 292 | 17 | 37.3 | 89 |
| supply-demand | economics | pass | - | 29.2 | 101 | 21 | 118 | 41 | 29.5 | 96 |
| korean-blocks | language | pass | - | 17.2 | 62 | 5 | 80 | 13 | 17.4 | 50 |
| sentence-tree | language | pass | - | 20.5 | 68 | 6 | 83 | 10 | 20.6 | 61 |
| octave | music | fail | - | 24.2 | 61 | 39 | 0 | 0 | 24.3 | 59 |
| water-cycle | geography | pass | - | 15.1 | 89 | 5 | 91 | 14 | 15.3 | 49 |
| git-branch | software tools | pass | - | 21.8 | 84 | 5 | 94 | 15 | 22.0 | 48 |

## Failures

- **quadratic**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast. #0      curveLine (your file) (guest) #1      frame (your file) (guest) #0      Guard.tick (package:visual_script/src/guard.dart:49:7) #1      VisualPlugin.configureForRuntime.<anonymous closure> (package:visual_script/src/bridge.dart:739:36) #2      TypedRuntimeInterop.invokeTypedExternal (package:dart_eval/src/eval/runtime/typed_interop_runtime.dart:1699:26) #3      TypedInterop.invokeExternal (package:dart_eval/src/eval/runtime/type...
  - Step 2: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 3: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 4: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
  - Step 1 with a = -2: frame threw: The visual ran for more than 400 ms without returning and was stopped. Look for a loop that never ends or work that grows too fast.
- **pythagoras**, attempt 1:
  - Step 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 2: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 3: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 1 with a = 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
  - Step 2 with a = 1: frame threw: frame: A list is built without its element type, so it is List<dynamic> where List<P> is needed. Write the type on every list literal (<P>[...]) and on .map(...).toList() results (List<P>.from(...) or a for loop that adds to a <P>[] list).
- **octave**, attempt 1:
  - Step 3: The label "In phase" of dot "sync0" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
