# Visual eval: look-1

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 18 of 20
- **Passing after one repair**: 20 of 20
- **Time to first frame** (passing): median 20.4 s, worst 42.6 s; all requests: median 20.4 s, worst 42.6 s
- **Model call**: median 16.0 s, worst 41.3 s
- **Lines written** (final attempt): median 55
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 25, highest 54

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | pass | - | 39 | 16.4 | 2232 | 831 | 605 | 504 | 20.6 | 59 |
| circuit | physics | pass | - | 46 | 18.3 | 521 | 863 | 470 | 188 | 20.4 | 60 |
| tcp-handshake | networking | pass | - | 39 | 10.8 | 300 | 24 | 228 | 64 | 11.4 | 36 |
| animal-cell | biology | pass | - | 46 | 10.0 | 241 | 47 | 720 | 54 | 11.1 | 57 |
| heart | biology | pass | - | 32 | 16.0 | 273 | 740 | 851 | 90 | 17.9 | 55 |
| water-molecule | chemistry | pass | - | 36 | 16.8 | 115 | 14 | 167 | 24 | 17.1 | 42 |
| methane-combustion | chemistry | pass | - | 36 | 34.6 | 135 | 432 | 224 | 19 | 35.4 | 57 |
| ww2-timeline | history | pass | - | 25 | 15.9 | 193 | 28 | 446 | 31 | 16.6 | 51 |
| silk-road | history | pass | - | 43 | 20.4 | 186 | 661 | 521 | 118 | 21.9 | 50 |
| quadratic | maths | pass | - | 39 | 27.7 | 225 | 616 | 256 | 25 | 28.9 | 61 |
| pythagoras | maths | pass | - | 29 | 20.8 | 127 | 18 | 251 | 59 | 21.3 | 59 |
| two-dice | maths | pass | - | 54 | 13.2 | 125 | 649 | 910 | 24 | 14.9 | 50 |
| bubble-sort | algorithms | pass | - | 39 | 41.3 | 309 | 24 | 931 | 67 | 42.6 | 72 |
| bfs | algorithms | pass | - | 36 | 16.6 | 168 | 98 | 372 | 118 | 17.4 | 87 |
| supply-demand | economics | pass | - | 29 | 20.1 | 215 | 43 | 182 | 39 | 20.6 | 58 |
| korean-blocks | language | pass | - | 29 | 16.0 | 113 | 13 | 171 | 53 | 16.3 | 49 |
| sentence-tree | language | pass | - | 43 | 14.1 | 155 | 24 | 161 | 15 | 14.5 | 54 |
| octave | music | fail | pass | 39 | 14.5 + 11.5 | 142 + 135 | 75 + 59 | 0 + 194 | 0 + 27 | 26.6 | 43 / 49 |
| water-cycle | geography | fail | pass | 43 | 9.8 + 10.3 | 115 + 104 | 22 + 15 | 0 + 158 | 0 + 19 | 20.5 | 39 / 38 |
| git-branch | software tools | pass | - | 43 | 12.0 | 123 | 8 | 160 | 23 | 12.3 | 47 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 39 | 3 | 2 | 2 | 3 | 2 | 3 | 3 | The scene is a plain graph with a thin arc and a tiny ball and no launcher (cannon or thrower), so there is no hero object, and the lower third of the stage is empty ground while the labels 'Path' and 'Lands' are small and the ball is barely visible. |
| circuit | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The circuit is a thin-lined triangle with small dots and a tiny switch, the Ω symbol renders as a missing-glyph box in the title and panel, and the wires stop short of the battery and bulb, so it reads as a plain diagram rather than a crafted illustration. |
| tcp-handshake | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The scene is just a small laptop and server joined by one thin line on a generic city skyline, so it feels sparse and says little about a handshake, with no packets or SYN/ACK messages shown and the large empty middle of the stage left unused. |
| animal-cell | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | The organelles are small and equally weighted inside a large, mostly empty cell, so there is no clear hero, and the labels are small and overlap or crowd the shapes (Nucleus touching the ER, Cell membrane floating loose below the outline). |
| heart | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a flat flowchart of small boxes and thin arrows with only a tiny lung icon as illustration, no heart drawn, and a generic backdrop, so the topic is not recognisable as an illustrated heart. |
| water-molecule | 36 | 2 | 3 | 2 | 3 | 3 | 2 | 2 | The molecule is small and thin-lined in the middle of a mostly empty stage, with the partial-charge badges showing missing-glyph boxes instead of delta symbols and floating loosely away from the atoms, over a generic tiled-wall backdrop. |
| methane-combustion | 36 | 2 | 2 | 2 | 3 | 3 | 2 | 3 | The three small molecules are drawn as thin flat ball-and-stick marks in a mostly empty stage with a generic tiled-wall backdrop, so there is no hero subject, little depth or glow, and the caption is small while the bond-breaking and rearranging story is not shown. |
| ww2-timeline | 25 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | The scene is a thin timeline of small dots and tiny labels on a generic faint map backdrop, with no hero illustration, and the 'War in Europe' bar crosses the Fall of France and Stalingrad leader lines and cramps the labels. |
| silk-road | 43 | 2 | 2 | 3 | 3 | 3 | 3 | 3 | The scene is a sparse scatter of identical small market stalls and a castle on a mostly empty map with no visible route line, rivers or terrain, so nothing dominates and it reads as a generic diagram rather than a Silk Road map. |
| quadratic | 39 | 3 | 3 | 2 | 3 | 3 | 2 | 2 | It is a plain graph on a generic backdrop with small labels and a flat clipped curve at y=10 that looks broken, so it lacks a hero illustration and atmospheric setting. |
| pythagoras | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The triangle itself is barely visible and the squares are mismatched, overlapping rectangles and a skewed parallelogram on a generic graph-paper backdrop, so it reads as a plain diagram rather than an illustrated Pythagorean scene. |
| two-dice | 54 | 4 | 3 | 3 | 3 | 3 | 2 | 4 | The scene is a standard bar chart on a generic gradient backdrop with no dice imagery, so it reads as a plain diagram rather than an illustration, and the axis and count labels are small for a phone held sideways. |
| bubble-sort | 39 | 3 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a generic bar chart with a plain gradient backdrop and no hero object or bubble-themed illustration, so the topic is only conveyed by small, thin labels, and the final state leaves the two highlighted bars with the same weight as the rest. |
| bfs | 36 | 2 | 2 | 3 | 3 | 2 | 2 | 3 | It is a generic small-node graph diagram with a mostly empty stage and a generic starry or sky backdrop, so nothing about it reads as a hand-made illustration, and the node labels and queue text are modest in size. |
| supply-demand | 29 | 3 | 2 | 1 | 3 | 2 | 1 | 3 | It is a plain line chart with thin curves, small dots and a generic gradient backdrop, so there is no hero object, no illustration of a market and no sense of depth or setting. |
| korean-blocks | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The Korean glyphs render as missing-character boxes and only a single syllable block is shown, so the scene reads as generic small boxes joined by thin arrows on an empty backdrop rather than an illustration of letters stacking into a syllable block. |
| sentence-tree | 43 | 3 | 2 | 2 | 4 | 2 | 2 | 4 | It is a generic node-and-line tree with no illustration of cat, mouse or chase, so there is no hero object, and the starry night and sky day backdrops have nothing to do with sentence structure. |
| octave | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | The scene is a plain line graph of a single sine wave on a generic starry/pastel backdrop with small axis text and a side panel, lacking any illustrated subject tied to sound or pitch, and it shows only one wave rather than both 440 Hz and 880 Hz. |
| water-cycle | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The scene has no clear hero subject and the Stage 4 runoff step is barely shown: a tiny dot and short arrow by the mountain, with no visible river, and a stray small cloud overlapping the 'wind' label in the day render. |
| git-branch | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | The scene is a generic node-and-line graph on a plain starry or sky gradient with no git-specific illustration or clear hero object, and the small labels ('feature', 'merge') are thin and hard to read on a phone. |

## Failures

- **octave**, attempt 1:
  - Step 2: The label "A 880 Hz" of line "a880" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **water-cycle**, attempt 1:
  - Step 1: The label "rivers" of the link from "mtn" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "rivers" of the link from "mtn" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "rivers" of the link from "mtn" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "rivers" of the link from "mtn" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
