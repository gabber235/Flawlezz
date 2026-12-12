# Visual eval: after-1

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku`)
- **Passing first try**: 3 of 20
- **Passing after one repair**: 11 of 20
- **Time to first frame** (passing): median 42.1 s, worst 97.0 s; all requests: median 33.4 s, worst 97.0 s
- **Model call**: median 17.2 s, worst 54.5 s
- **Lines written** (final attempt): median 66

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | pass | 29.5 + 13.5 | 1137 + 294 | 606 + 513 | 0 + 402 | 0 + 900 | 46.9 | 93 / 94 |
| circuit | physics | fail | fail | 27.5 + 17.0 | 109 + 126 | 435 + 42 | 14 + 15 | 109 + 39 | 45.4 | 61 / 68 |
| tcp-handshake | networking | pass | - | 16.2 | 138 | 11 | 215 | 36 | 16.6 | 57 |
| animal-cell | biology | fail | fail | 14.1 + 6.3 | 133 + 76 | 11 + 5 | 0 + 210 | 0 + 41 | 20.9 | 37 / 37 |
| heart | biology | fail | pass | 18.8 + 11.9 | 111 + 91 | 0 + 16 | 0 + 248 | 0 + 33 | 31.2 | 66 / 66 |
| water-molecule | chemistry | fail | pass | 16.7 + 11.9 | 89 + 100 | 7 + 4 | 0 + 135 | 0 + 65 | 29.0 | 48 / 48 |
| methane-combustion | chemistry | pass | - | 44.6 | 126 | 1161 | 173 | 29 | 46.1 | 111 |
| ww2-timeline | history | fail | fail | 18.2 + 10.1 | 72 + 57 | 13 + 6 | 0 + 211 | 0 + 26 | 28.7 | 63 / 63 |
| silk-road | history | fail | fail | 20.7 + 9.3 | 64 + 137 | 11 + 9 | 0 + 243 | 0 + 35 | 30.5 | 52 / 52 |
| quadratic | maths | fail | pass | 45.8 + 8.4 | 117 + 86 | 507 + 22 | 146 + 144 | 26 + 17 | 55.3 | 95 / 95 |
| pythagoras | maths | fail | pass | 54.5 + 42.0 | 208 + 103 | 34 + 6 | 0 + 117 | 0 + 19 | 97.0 | 87 / 106 |
| two-dice | maths | fail | fail | 23.0 + 7.6 | 92 + 83 | 29 + 21 | 0 + 0 | 0 + 0 | 30.8 | 83 / 83 |
| bubble-sort | algorithms | fail | pass | 42.1 + 23.6 | 114 + 109 | 390 + 5 | 487 + 413 | 19 + 14 | 67.3 | 73 / 76 |
| bfs | algorithms | fail | fail | 36.5 + 14.5 | 104 + 77 | 401 + 5 | 0 + 0 | 0 + 0 | 51.6 | 89 / 90 |
| supply-demand | economics | fail | pass | 29.2 + 12.5 | 73 + 74 | 16 + 11 | 0 + 164 | 0 + 33 | 42.1 | 96 / 94 |
| korean-blocks | language | pass | - | 17.2 | 81 | 6 | 109 | 26 | 17.4 | 50 |
| sentence-tree | language | fail | fail | 20.5 + 21.0 | 81 + 72 | 7 + 12 | 0 + 0 | 0 + 0 | 41.7 | 61 / 61 |
| octave | music | fail | pass | 24.2 + 8.9 | 65 + 70 | 48 + 20 | 0 + 98 | 0 + 13 | 33.4 | 59 / 58 |
| water-cycle | geography | fail | fail | 15.1 + 8.2 | 61 + 60 | 4 + 4 | 0 + 95 | 0 + 19 | 23.6 | 49 / 50 |
| git-branch | software tools | fail | fail | 21.8 + 7.6 | 64 + 58 | 5 + 5 | 0 + 0 | 0 + 0 | 29.6 | 48 / 48 |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Launch" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **circuit**, attempt 1:
  - Step 1: drawing failed: Multiple exceptions (3) were detected during the running of the current test, and at least one was unexpected.
- **circuit**, attempt 2:
  - Step 1: drawing failed: Multiple exceptions (5) were detected during the running of the current test, and at least one was unexpected.
- **animal-cell**, attempt 1:
  - Step 1: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 4: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 5: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
- **animal-cell**, attempt 2:
  - Step 1: Text "Cell membrane" has a contrast of 3.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "Nucleus" has a contrast of 2.5:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "Cell membrane" has a contrast of 3.6:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "Nucleus" has a contrast of 2.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "Nucleus" has a contrast of 2.7:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **heart**, attempt 1:
  - Step name "Right atrium to right ventricle" has 31 characters; keep step names to 28.
  - Step name "Left atrium to left ventricle" has 29 characters; keep step names to 28.
- **water-molecule**, attempt 1:
  - Step 2: Things "o" and "angle" overlap. Move them further apart (their "at" values are too close).
  - Step 3: The caption "Oxygen pulls shared electrons toward itself, so it gets a partial negative charge (δ−) and each hydrogen gets a partial positive charge (δ+). The uneven charge makes water polar." has 178 characters; keep it to 150 or shorten it.
  - Step 3: Things "o" and "angle" overlap. Move them further apart (their "at" values are too close).
- **ww2-timeline**, attempt 1:
  - Step 3: The event label "Operation Barbarossa" has no free spot on the timeline. Use fewer events or shorter labels.
- **ww2-timeline**, attempt 2:
  - Step 1: Text "V-E Day" has a contrast of 4.5:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **silk-road**, attempt 1:
  - Step 4: Value "Goods" "Spices, textiles" has 16 characters; keep it to 14 or shorten it.
- **silk-road**, attempt 2:
  - Step 2: Text "camel" has a contrast of 1.6:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **quadratic**, attempt 1:
  - Step 2: Text "Axis of symmetry" has a contrast of 4.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "Axis of symmetry" has a contrast of 4.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 4: Text "a = 1" has a contrast of 4.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **pythagoras**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: type 'List<dynamic>' is not a subtype of type 'List<P>' #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine....
  - Step 2: frame threw: frame: dart_eval runtime exception: type 'List<dynamic>' is not a subtype of type 'List<P>' #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine....
  - Step 3: frame threw: frame: dart_eval runtime exception: type 'List<dynamic>' is not a subtype of type 'List<P>' #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine....
  - Step 1 with a = 1: frame threw: frame: dart_eval runtime exception: type 'List<dynamic>' is not a subtype of type 'List<P>' #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine....
  - Step 2 with a = 1: frame threw: frame: dart_eval runtime exception: type 'List<dynamic>' is not a subtype of type 'List<P>' #0      <anonymous closure> (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine....
- **two-dice**, attempt 1:
  - Step 1: Things "c11" and "c12" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c12" and "c13" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c13" and "c14" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c14" and "c15" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c15" and "c16" overlap. Move them further apart (their "at" values are too close).
- **two-dice**, attempt 2:
  - Step 1: Things "c11" and "c12" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c12" and "c13" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c13" and "c14" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c14" and "c15" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c15" and "c16" overlap. Move them further apart (their "at" values are too close).
- **bubble-sort**, attempt 1:
  - Step 1: Text "8" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "9" has a contrast of 4.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "8" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "8" has a contrast of 3.9:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 4: Text "9" has a contrast of 3.7:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bfs**, attempt 1:
  - Step 1: Things "A" and "B" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "A" and "C" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "B" and "D" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "B" and "E" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "C" and "E" overlap. Move them further apart (their "at" values are too close).
- **bfs**, attempt 2:
  - Step 1: Things "A" and "B" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "A" and "C" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "B" and "D" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "B" and "E" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "C" and "E" overlap. Move them further apart (their "at" values are too close).
- **supply-demand**, attempt 1:
  - Step 2: The label "Demand" of line "demand" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Demand" of line "demand" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **sentence-tree**, attempt 1:
  - Step 2: Things "NP" and "N1" overlap. Move them further apart.
  - Step 2: Things "NP2" and "N2" overlap. Move them further apart.
  - Step 2: Things "N1" and "Det2" overlap. Move them further apart.
  - Step 3: Things "NP" and "N1" overlap. Move them further apart.
  - Step 3: Things "NP2" and "Det2" overlap. Move them further apart.
- **sentence-tree**, attempt 2:
  - Step 2: Things "NP2" and "Det2" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "NP2" and "Det2" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "Det1" and "w1" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "N1" and "w2" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "V" and "w3" overlap. Move them further apart (their "at" values are too close).
- **octave**, attempt 1:
  - Step 2: The label "Low note" of line "low" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "In phase" of dot "sync0" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Low note" of line "low" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **water-cycle**, attempt 1:
  - Step 3: Value "Stage" "Rain over mountains" has 19 characters; keep it to 14 or shorten it.
  - Step 4: Value "Stage" "Rivers flow to sea" has 18 characters; keep it to 14 or shorten it.
- **water-cycle**, attempt 2:
  - Step 1: Text "Sea" has a contrast of 4.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **git-branch**, attempt 1:
  - Step 1: Things "c3" and "ptrMain" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "c3" and "ptrMain" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "f2" and "ptrFeat" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "f2" and "ptrFeat" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "m" and "ptrMain" overlap. Move them further apart (their "at" values are too close).
- **git-branch**, attempt 2:
  - Step 1: Things "c1" and "c2" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "c2" and "c3" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "c1" and "c2" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "c2" and "c3" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "c2" and "f1" overlap. Move them further apart (their "at" values are too close).
