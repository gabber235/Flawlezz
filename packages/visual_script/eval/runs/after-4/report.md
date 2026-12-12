# Visual eval: after-4

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 18 of 20
- **Passing after one repair**: 20 of 20
- **Time to first frame** (passing): median 16.5 s, worst 38.1 s; all requests: median 16.5 s, worst 38.1 s
- **Model call**: median 15.6 s, worst 33.0 s
- **Lines written** (final attempt): median 54

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 14.5 | 975 | 455 | 163 | 217 | 16.3 | 55 |
| circuit | physics | pass | - | 19.9 | 133 | 408 | 96 | 49 | 20.6 | 63 |
| tcp-handshake | networking | pass | - | 11.3 | 75 | 7 | 135 | 16 | 11.5 | 47 |
| animal-cell | biology | pass | - | 13.6 | 98 | 11 | 146 | 54 | 13.9 | 36 |
| heart | biology | pass | - | 13.7 | 96 | 10 | 180 | 14 | 14.0 | 57 |
| water-molecule | chemistry | pass | - | 15.6 | 58 | 4 | 96 | 14 | 15.8 | 43 |
| methane-combustion | chemistry | pass | - | 24.7 | 89 | 326 | 71 | 20 | 25.2 | 72 |
| ww2-timeline | history | pass | - | 11.4 | 88 | 428 | 165 | 18 | 12.1 | 41 |
| silk-road | history | pass | - | 13.6 | 63 | 307 | 115 | 23 | 14.1 | 41 |
| quadratic | maths | pass | - | 33.0 | 122 | 505 | 114 | 158 | 33.9 | 67 |
| pythagoras | maths | fail | pass | 20.5 + 10.9 | 82 + 75 | 10 + 13 | 0 + 151 | 0 + 42 | 31.8 | 59 / 59 |
| two-dice | maths | pass | - | 15.1 | 101 | 565 | 658 | 52 | 16.5 | 54 |
| bubble-sort | algorithms | pass | - | 27.6 | 94 | 357 | 348 | 14 | 28.4 | 71 |
| bfs | algorithms | pass | - | 16.7 | 79 | 18 | 193 | 16 | 17.0 | 79 |
| supply-demand | economics | pass | - | 14.7 | 60 | 6 | 87 | 10 | 14.9 | 52 |
| korean-blocks | language | fail | pass | 20.6 + 17.1 | 77 + 131 | 4 + 3 | 79 + 120 | 9 + 21 | 38.1 | 37 / 29 |
| sentence-tree | language | pass | - | 19.2 | 180 | 8 | 185 | 13 | 19.6 | 53 |
| octave | music | pass | - | 15.1 | 192 | 81 | 239 | 30 | 15.6 | 47 |
| water-cycle | geography | pass | - | 12.1 | 124 | 16 | 188 | 46 | 12.4 | 40 |
| git-branch | software tools | pass | - | 19.2 | 75 | 8 | 165 | 18 | 19.5 | 55 |

## Failures

- **pythagoras**, attempt 1:
  - Step 3: The scene has 5 values; show at most 4.
  - Step 4: The scene has 6 values; show at most 4.
  - Step 3 with a = 1: The scene has 5 values; show at most 4.
  - Step 4 with a = 1: The scene has 6 values; show at most 4.
  - Step 3 with a = 6: The scene has 5 values; show at most 4.
- **korean-blocks**, attempt 1:
  - Step 2: Text "ㅎ" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "ㅏ" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "ㄴ" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "ㄱ" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
  - Step 2: Text "ㅡ" is covered by something drawn over it. Draw it later in the Stack, or move it to a free spot.
