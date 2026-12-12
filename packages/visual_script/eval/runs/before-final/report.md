# Visual eval: before-final

- **Guide**: `guide_before.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 15 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame** (passing): median 31.6 s, worst 71.4 s; all requests: median 31.9 s, worst 71.4 s
- **Model call**: median 21.8 s, worst 69.2 s
- **Lines written** (final attempt): median 68

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 21.2 | 1070 | 676 | 429 | 1057 | 24.5 | 71 |
| circuit | physics | pass | - | 28.3 | 178 | 369 | 53 | 21 | 29.0 | 61 |
| tcp-handshake | networking | pass | - | 13.8 | 113 | 359 | 158 | 25 | 14.4 | 54 |
| animal-cell | biology | pass | - | 38.9 | 101 | 382 | 130 | 19 | 39.5 | 71 |
| heart | biology | pass | - | 31.2 | 141 | 13 | 216 | 42 | 31.6 | 72 |
| water-molecule | chemistry | fail | fail | 20.4 + 11.2 | 81 + 83 | 5 + 3 | 0 + 98 | 0 + 15 | 31.9 | 64 / 64 |
| methane-combustion | chemistry | pass | - | 69.2 | 301 | 1677 | 84 | 55 | 71.4 | 113 |
| ww2-timeline | history | pass | - | 21.8 | 125 | 492 | 191 | 43 | 22.7 | 88 |
| silk-road | history | pass | - | 36.3 | 86 | 21 | 139 | 59 | 36.6 | 65 |
| quadratic | maths | fail | pass | 33.3 + 11.8 | 97 + 143 | 452 + 25 | 0 + 143 | 0 + 22 | 46.0 | 64 / 64 |
| pythagoras | maths | fail | pass | 38.3 + 16.1 | 290 + 86 | 6 + 3 | 130 + 117 | 60 + 34 | 55.1 | 95 / 97 |
| two-dice | maths | pass | - | 19.3 | 222 | 30 | 807 | 33 | 20.4 | 74 |
| bubble-sort | algorithms | pass | - | 43.5 | 65 | 729 | 341 | 9 | 44.6 | 88 |
| bfs | algorithms | fail | fail | 37.9 + 15.4 | 122 + 78 | 44 + 9 | 181 + 179 | 32 + 20 | 54.0 | 102 / 102 |
| supply-demand | economics | pass | - | 42.7 | 108 | 14 | 88 | 96 | 43.0 | 68 |
| korean-blocks | language | pass | - | 31.6 | 70 | 374 | 116 | 19 | 32.2 | 57 |
| sentence-tree | language | pass | - | 26.0 | 56 | 5 | 82 | 13 | 26.2 | 60 |
| octave | music | pass | - | 20.4 | 65 | 12 | 91 | 88 | 20.7 | 44 |
| water-cycle | geography | fail | pass | 20.0 + 9.7 | 63 + 45 | 2 + 1 | 78 + 74 | 9 + 9 | 29.9 | 58 / 58 |
| git-branch | software tools | pass | - | 14.1 | 55 | 2 | 62 | 8 | 14.3 | 46 |

## Failures

- **water-molecule**, attempt 1:
  - Step 4: The caption "Oxygen pulls shared electrons toward itself, so it is partly negative (δ−) and the hydrogens are partly positive (δ+). The bent shape keeps these charges from cancelling, so water is polar." has 189 characters; keep it to 180 or shorten it.
- **water-molecule**, attempt 2:
  - Step 1: Text "O" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "H" has a contrast of 1.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **quadratic**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      pt (your file) (guest) #2      curve (your file) (guest) #3      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_mac...
  - Step 2: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      pt (your file) (guest) #2      curve (your file) (guest) #3      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_mac...
  - Step 3: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      pt (your file) (guest) #2      curve (your file) (guest) #3      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_mac...
  - Step 4: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      pt (your file) (guest) #2      curve (your file) (guest) #3      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_mac...
  - Step 4 with a = 0.25: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      pt (your file) (guest) #2      curve (your file) (guest) #3      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_mac...
- **pythagoras**, attempt 1:
  - Step 2: Text "a²" has a contrast of 1.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "b²" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bfs**, attempt 1:
  - Step 1: Text "A" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "B" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "C" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "D" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "E" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bfs**, attempt 2:
  - Step 1: Text "A" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "B" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "C" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "D" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "E" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **water-cycle**, attempt 1:
  - Step 1: Text "Sea" has a contrast of 1.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
