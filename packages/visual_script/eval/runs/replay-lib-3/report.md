# Visual eval: replay-lib-3

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (OpenRouter, reasoning effort low)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 19 of 20
- **Passing after one repair**: 19 of 20
- **Time to first frame**, search included (passing): median 22.2 s, worst 32.4 s; all requests: median 22.2 s, worst 32.4 s
- **Model call** (with its search turns): median 21.5 s, worst 32.0 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 21.5 s, worst 32.0 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 7 of 20 (look -); fallback to basic parts: 13 (look -)
- **Lines written** (final attempt): median 53
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 10 of 11
- **Passing after one repair**: 10 of 11
- **Time to first frame**, search included (passing): median 19.3 s, worst 37.5 s; all requests: median 18.6 s, worst 37.5 s
- **Model call** (with its search turns): median 18.4 s, worst 37.1 s
- **Model stages** (every answer): thinking median 0.0 s, worst 0.0 s; writing median 18.4 s, worst 37.1 s; output tokens median 0, worst 0, of which thinking median 0, worst 0
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 11 (look -); fallback to basic parts: 9 (look -)
- **Lines written** (final attempt): median 44
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): -

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no | - |  | pass | - | - | 18.1 | 1670 | 707 | 240 | 323 | 21.0 | 50 |
| circuit | seen | no | - |  | pass | - | - | 22.4 | 172 | 37 | 145 | 90 | 22.8 | 56 |
| tcp-handshake | seen | no | - |  | pass | - | - | 13.2 | 118 | 17 | 110 | 13 | 13.5 | 42 |
| animal-cell | seen | no | - |  | pass | - | - | 13.0 | 245 | 16 | 209 | 27 | 13.5 | 29 |
| heart | seen | yes | - |  | pass | - | - | 21.8 | 116 | 15 | 242 | 18 | 22.2 | 56 |
| water-molecule | seen | yes | - |  | pass | - | - | 11.3 | 89 | 3 | 167 | 13 | 11.6 | 43 |
| methane-combustion | seen | no | - |  | pass | - | - | 23.8 | 94 | 360 | 107 | 21 | 24.4 | 53 |
| ww2-timeline | seen | no | - |  | pass | - | - | 29.0 | 151 | 18 | 269 | 44 | 29.5 | 53 |
| silk-road | seen | yes | - |  | pass | - | - | 24.9 | 67 | 34 | 216 | 18 | 25.3 | 57 |
| quadratic | seen | no | - |  | fail | - | - | 16.3 | 105 | 368 | 0 | 0 | 16.8 | 70 |
| pythagoras | seen | no | - |  | pass | - | - | 27.5 | 286 | 49 | 151 | 108 | 28.1 | 64 |
| two-dice | seen | no | - |  | pass | - | - | 21.5 | 187 | 401 | 488 | 17 | 22.6 | 56 |
| bubble-sort | seen | yes | - |  | pass | - | - | 28.3 | 61 | 8 | 315 | 17 | 28.7 | 62 |
| bfs | seen | yes | - |  | pass | - | - | 32.0 | 82 | 17 | 250 | 17 | 32.4 | 58 |
| supply-demand | seen | no | - |  | pass | - | - | 16.6 | 71 | 10 | 91 | 15 | 16.8 | 45 |
| korean-blocks | seen | yes | - |  | pass | - | - | 20.7 | 74 | 5 | 101 | 19 | 20.9 | 51 |
| sentence-tree | seen | no | - |  | pass | - | - | 25.9 | 65 | 347 | 110 | 10 | 26.5 | 52 |
| octave | seen | yes | - |  | pass | - | - | 21.5 | 43 | 68 | 115 | 16 | 21.7 | 49 |
| water-cycle | seen | no | - |  | pass | - | - | 13.1 | 48 | 4 | 88 | 14 | 13.3 | 38 |
| git-branch | seen | no | - |  | pass | - | - | 18.1 | 49 | 6 | 87 | 7 | 18.2 | 55 |
| photosynthesis | held-out | no | - |  | pass | - | - | 16.6 | 41 | 3 | 71 | 12 | 16.8 | 39 |
| eye-focus | held-out | yes | - |  | pass | - | - | 20.6 | 38 | 2 | 58 | 19 | 20.7 | 41 |
| lever | held-out | no | - |  | pass | - | - | 27.8 | 35 | 4 | 118 | 30 | 28.0 | 44 |
| dns-lookup | held-out | no | - |  | pass | - | - | 27.4 | 43 | 7 | 164 | 8 | 27.6 | 58 |
| epidemic | held-out | no | - |  | pass | - | - | 16.4 | 65 | 743 | 119 | 35 | 17.4 | 74 |
| moon-phases | held-out | no | - |  | pass | - | - | 16.0 | 44 | 9 | 138 | 9 | 16.2 | 39 |
| binary-search | held-out | no | - |  | pass | - | - | 18.4 | 61 | 22 | 103 | 10 | 18.6 | 38 |
| french-revolution | held-out | no | - |  | fail | - | - | 15.6 | 74 | 9 | 0 | 0 | 15.7 | 46 |
| spanish-verbs | held-out | no | - |  | pass | - | - | 16.7 | 75 | 330 | 224 | 8 | 17.4 | 43 |
| doppler | held-out | yes | - |  | pass | - | - | 19.2 | 34 | 3 | 85 | 12 | 19.3 | 56 |
| magellan | held-out | no | - |  | pass | - | - | 37.1 | 99 | 32 | 236 | 10 | 37.5 | 67 |

## Failures

- **quadratic**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 2: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 3: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 1 with a = -1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 2 with a = -1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
- **french-revolution**, attempt 1:
  - Step 2: The label "Suspects law" of prop "document" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Napoleon" of prop "cannon" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Suspects law" of prop "document" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Napoleon" of prop "cannon" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
