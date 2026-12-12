# Visual eval: before

- **Guide**: `guide_before.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku`)
- **Passing first try**: 9 of 20
- **Passing after one repair**: 19 of 20
- **Time to first frame** (passing): median 48.8 s, worst 88.9 s; all requests: median 48.8 s, worst 88.9 s
- **Model call**: median 30.9 s, worst 87.8 s
- **Lines written** (final attempt): median 77

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | pass | 30.9 + 16.8 | 1925 + 238 | 265 + 56 | 368 + 235 | 996 + 579 | 52.3 | 81 / 81 |
| circuit | physics | fail | pass | 45.4 + 13.0 | 289 + 140 | 441 + 19 | 202 + 174 | 186 + 107 | 59.9 | 78 / 78 |
| tcp-handshake | networking | fail | pass | 23.0 + 9.7 | 145 + 86 | 28 + 2 | 126 + 122 | 24 + 17 | 33.3 | 42 / 43 |
| animal-cell | biology | pass | - | 46.8 | 113 | 26 | 163 | 22 | 47.2 | 79 |
| heart | biology | pass | - | 32.4 | 143 | 509 | 219 | 48 | 33.3 | 85 |
| water-molecule | chemistry | pass | - | 40.4 | 144 | 586 | 132 | 25 | 41.3 | 75 |
| methane-combustion | chemistry | pass | - | 87.8 | 300 | 622 | 188 | 34 | 88.9 | 150 |
| ww2-timeline | history | fail | pass | 41.9 + 12.4 | 105 + 96 | 417 + 8 | 185 + 148 | 15 + 14 | 55.3 | 68 / 70 |
| silk-road | history | fail | fail | 39.4 + 8.1 | 90 + 70 | 430 + 3 | 0 + 175 | 0 + 17 | 48.2 | 61 / 61 |
| quadratic | maths | fail | pass | 68.0 + 10.8 | 156 + 89 | 244 + 33 | 214 + 118 | 21 + 12 | 79.7 | 98 / 98 |
| pythagoras | maths | fail | pass | 45.6 + 16.1 | 63 + 61 | 9 + 2 | 124 + 121 | 30 + 31 | 62.1 | 51 / 51 |
| two-dice | maths | fail | pass | 37.7 + 15.4 | 143 + 134 | 33 + 34 | 477 + 436 | 24 + 23 | 54.4 | 92 / 95 |
| bubble-sort | algorithms | fail | pass | 70.4 + 11.7 | 125 + 114 | 440 + 11 | 391 + 420 | 13 + 33 | 83.6 | 108 / 108 |
| bfs | algorithms | fail | pass | 26.3 + 20.2 | 107 + 93 | 13 + 4 | 182 + 183 | 15 + 12 | 47.1 | 121 / 133 |
| supply-demand | economics | pass | - | 49.1 | 82 | 4 | 101 | 37 | 49.3 | 61 |
| korean-blocks | language | pass | - | 38.1 | 114 | 6 | 206 | 15 | 38.4 | 65 |
| sentence-tree | language | pass | - | 32.6 | 99 | 3 | 122 | 32 | 32.9 | 77 |
| octave | music | pass | - | 21.3 | 140 | 60 | 141 | 29 | 21.7 | 75 |
| water-cycle | geography | fail | pass | 32.7 + 15.7 | 85 + 93 | 3 + 1 | 104 + 105 | 24 + 13 | 48.8 | 56 / 56 |
| git-branch | software tools | pass | - | 29.2 | 74 | 2 | 99 | 16 | 29.4 | 55 |

## Failures

- **projectile**, attempt 1:
  - Step 1: Text "45°" and text "drag to change launch angle" overlap by 23 x 7 units. Move one of them.
- **circuit**, attempt 1:
  - Step 1: Text "Resistance" and text "drag to change resistance" overlap by 71 x 12 units. Move one of them.
  - Step 2: Text "Resistance" and text "drag to change resistance" overlap by 71 x 15 units. Move one of them.
- **tcp-handshake**, attempt 1:
  - Step 2: Text "SYN seq=100" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **ww2-timeline**, attempt 1:
  - Step 1: Text "1945" has a contrast of 4.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "D-Day" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 6: Text "1944" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 6: Text "1945" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **silk-road**, attempt 1:
  - Step 1: Value label "Approx. km from Xi'an" has 21 characters; keep it to 20 or shorten it.
  - Step 2: Value label "Approx. km from Xi'an" has 21 characters; keep it to 20 or shorten it.
  - Step 3: Value label "Approx. km from Xi'an" has 21 characters; keep it to 20 or shorten it.
  - Step 4: Value label "Approx. km from Xi'an" has 21 characters; keep it to 20 or shorten it.
  - Step 5: Value label "Approx. km from Xi'an" has 21 characters; keep it to 20 or shorten it.
- **silk-road**, attempt 2:
  - Step 1: Text "Caravan route: east to west" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **quadratic**, attempt 1:
  - Step 1: Text "x" has a contrast of 4.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "y" has a contrast of 4.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 4: Text "x" has a contrast of 4.5:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 4: Text "y" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 4: Text "a = 1" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **pythagoras**, attempt 1:
  - Step 2: Text "a²" has a contrast of 1.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "b²" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "c²" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **two-dice**, attempt 1:
  - Step 1: Text "2" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "Ways" has a contrast of 4.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "2" has a contrast of 1.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "3" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 3: Text "3" has a contrast of 1.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bubble-sort**, attempt 1:
  - Step 1: Text "2" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "5" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "8" has a contrast of 1.9:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "1" has a contrast of 1.9:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "9" has a contrast of 1.9:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bfs**, attempt 1:
  - Step 1: Text "A" has a contrast of 1.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "B" has a contrast of 1.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "C" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "D" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 1: Text "E" has a contrast of 1.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **water-cycle**, attempt 1:
  - Step 1: Text "Sea" has a contrast of 1.0:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
