# Visual eval: replay-3

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (replayed) (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 20 of 20
- **Passing after one repair**: 20 of 20
- **Time to first frame** (passing): median 16.1 s, worst 36.7 s; all requests: median 16.1 s, worst 36.7 s
- **Model call**: median 15.6 s, worst 36.1 s
- **Lines written** (final attempt): median 49

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 15.5 | 862 | 372 | 228 | 603 | 17.6 | 68 |
| circuit | physics | pass | - | 17.6 | 99 | 293 | 80 | 100 | 18.1 | 44 |
| tcp-handshake | networking | pass | - | 11.3 | 78 | 288 | 129 | 110 | 11.9 | 44 |
| animal-cell | biology | pass | - | 13.5 | 100 | 24 | 141 | 20 | 13.8 | 38 |
| heart | biology | pass | - | 14.5 | 79 | 352 | 204 | 42 | 15.1 | 69 |
| water-molecule | chemistry | pass | - | 15.6 | 49 | 5 | 57 | 13 | 15.7 | 39 |
| methane-combustion | chemistry | pass | - | 23.8 | 152 | 7 | 65 | 14 | 24.1 | 67 |
| ww2-timeline | history | pass | - | 13.9 | 46 | 7 | 200 | 10 | 14.1 | 41 |
| silk-road | history | pass | - | 15.7 | 43 | 300 | 118 | 18 | 16.1 | 49 |
| quadratic | maths | pass | - | 36.1 | 101 | 353 | 147 | 17 | 36.7 | 66 |
| pythagoras | maths | pass | - | 24.3 | 55 | 13 | 156 | 85 | 24.6 | 48 |
| two-dice | maths | pass | - | 14.2 | 75 | 20 | 342 | 12 | 14.7 | 57 |
| bubble-sort | algorithms | pass | - | 32.9 | 102 | 632 | 390 | 21 | 34.0 | 57 |
| bfs | algorithms | pass | - | 32.9 | 117 | 515 | 220 | 22 | 33.8 | 84 |
| supply-demand | economics | pass | - | 16.8 | 100 | 9 | 75 | 11 | 17.0 | 55 |
| korean-blocks | language | pass | - | 15.2 | 58 | 3 | 60 | 8 | 15.4 | 47 |
| sentence-tree | language | pass | - | 14.1 | 54 | 5 | 58 | 8 | 14.2 | 52 |
| octave | music | pass | - | 17.0 | 47 | 29 | 60 | 11 | 17.1 | 44 |
| water-cycle | geography | pass | - | 10.2 | 40 | 7 | 85 | 13 | 10.4 | 39 |
| git-branch | software tools | pass | - | 15.2 | 49 | 3 | 97 | 9 | 15.4 | 46 |

## Failures

