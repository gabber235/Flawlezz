# Visual eval: look-2

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Passing first try**: 14 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame** (passing): median 20.7 s, worst 39.5 s; all requests: median 21.7 s, worst 47.9 s
- **Model call**: median 15.8 s, worst 38.5 s
- **Lines written** (final attempt): median 49
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 36, lowest 25, highest 46

Time to first frame adds the model call, compile, self check, layout check of every step and the first frame, for each attempt.

![Contact sheet](sheet.png)

| Request | Subject | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | physics | fail | pass | 43 | 15.8 + 9.8 | 812 + 125 | 177 + 28 | 0 + 312 | 0 + 190 | 27.3 | 52 / 53 |
| circuit | physics | pass | - | 39 | 18.8 | 122 | 292 | 149 | 90 | 19.4 | 46 |
| tcp-handshake | networking | pass | - | 39 | 11.8 | 97 | 6 | 157 | 48 | 12.1 | 44 |
| animal-cell | biology | pass | - | 36 | 9.0 | 67 | 283 | 207 | 20 | 9.6 | 31 |
| heart | biology | fail | fail | 36 | 24.7 + 22.8 | 77 + 72 | 302 + 14 | 0 + 0 | 0 + 0 | 47.9 | 71 / 72 |
| water-molecule | chemistry | fail | pass | 36 | 14.0 + 6.4 | 65 + 55 | 4 + 3 | 0 + 112 | 0 + 13 | 20.7 | 45 / 45 |
| methane-combustion | chemistry | pass | - | 32 | 29.5 | 105 | 14 | 103 | 13 | 29.8 | 59 |
| ww2-timeline | history | pass | - | 32 | 13.0 | 62 | 11 | 209 | 16 | 13.3 | 49 |
| silk-road | history | pass | - | 39 | 16.6 | 61 | 307 | 187 | 18 | 17.2 | 51 |
| quadratic | maths | pass | - | 39 | 35.5 | 84 | 700 | 160 | 649 | 37.1 | 59 |
| pythagoras | maths | pass | - | 36 | 23.2 | 75 | 11 | 143 | 52 | 23.5 | 50 |
| two-dice | maths | pass | - | 46 | 17.5 | 120 | 386 | 490 | 16 | 18.5 | 53 |
| bubble-sort | algorithms | pass | - | 43 | 38.5 | 96 | 455 | 424 | 18 | 39.5 | 51 |
| bfs | algorithms | pass | - | 32 | 21.4 | 78 | 20 | 255 | 20 | 21.7 | 80 |
| supply-demand | economics | pass | - | 36 | 15.4 | 68 | 12 | 69 | 17 | 15.6 | 47 |
| korean-blocks | language | pass | - | 25 | 22.1 | 72 | 13 | 112 | 10 | 22.3 | 48 |
| sentence-tree | language | fail | pass | 32 | 17.4 + 7.5 | 59 + 53 | 10 + 3 | 74 + 75 | 9 + 7 | 25.2 | 49 / 49 |
| octave | music | fail | fail | 43 | 14.0 + 8.2 | 42 + 50 | 98 + 98 | 0 + 0 | 0 + 0 | 22.5 | 41 / 41 |
| water-cycle | geography | fail | pass | 46 | 12.2 + 7.5 | 44 + 38 | 9 + 6 | 0 + 86 | 0 + 9 | 19.9 | 43 / 43 |
| git-branch | software tools | pass | - | 29 | 13.3 | 48 | 3 | 90 | 9 | 13.4 | 49 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 43 | 3 | 2 | 3 | 3 | 2 | 3 | 3 | The ball is a tiny dot with no launcher (cannon or kicker) and the scene is mostly a thin parabola on a graph grid, so there is no hero object and it reads as a generic chart rather than an illustrated projectile scene. |
| circuit | 39 | 2 | 2 | 2 | 3 | 3 | 3 | 3 | The circuit is a sparse diagram of small components joined by thin arrows with no clear hero object, and the bulb, battery and switch are tiny and flat, leaving much of the stage empty, with the day render losing the bulb's glow and the resistance panel showing a missing-glyph box instead of the Ω symbol. |
| tcp-handshake | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The laptop, server and a single thin line sit small in a mostly empty stage with a generic city skyline that has nothing to do with TCP, so the scene reads as a plain diagram rather than a full illustration of the handshake. |
| animal-cell | 36 | 3 | 2 | 2 | 3 | 3 | 2 | 2 | The organelles are small and spread thinly inside a plain blob with no hero object, and the Endoplasmic reticulum is just a floating label pill with no drawn structure, while the cell membrane label sits outside the shape with nothing pointing to it. |
| heart | 36 | 3 | 2 | 2 | 3 | 2 | 2 | 3 | The heart is shown as four equal plain circles joined by thin arrows with a tiny body figure and small lungs, so there is no hero heart illustration and the background is a generic blurry bokeh unrelated to the topic. |
| water-molecule | 36 | 2 | 3 | 2 | 3 | 3 | 2 | 2 | The molecule is small and thin-lined in a mostly empty stage with a generic tiled-wall backdrop, and the partial-charge labels show missing-glyph boxes (□) instead of the delta symbol, which looks broken. |
| methane-combustion | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is small flat ball-and-stick molecules floating in a mostly empty stage with a generic tiled lab wall, so there is no hero subject, little depth, and the headline text and the bonds-broken/formed panel are small. |
| ww2-timeline | 32 | 2 | 2 | 2 | 2 | 2 | 3 | 3 | The timeline is a thin line with small dots and small labels in the middle of a mostly empty stage, with no hero subject or illustration of the war itself, so it reads as a generic diagram over a faint map backdrop. |
| silk-road | 39 | 2 | 2 | 2 | 3 | 3 | 3 | 3 | Small, evenly weighted icons (castles, stalls, a tree) sit sparsely on a mostly empty map with no clear hero, and the thin dashed arrows plus a generic faint landmass backdrop make the route feel flat rather than a rich illustrated Silk Road. |
| quadratic | 39 | 3 | 2 | 2 | 3 | 2 | 2 | 4 | It is a plain graph of thin lines and small dots on a generic gradient backdrop (starry night, soft sky by day) with small axis labels, so there is no hero object and nothing beyond the parabola to tie it to the topic. |
| pythagoras | 36 | 3 | 2 | 2 | 3 | 3 | 2 | 2 | The squares are drawn as thin flat outlines with a tilted c² shape that doesn't actually form a square on the hypotenuse, the a² square overlaps the axis and labels (A, a²) crowd each other, and the backdrop is a generic gradient/starfield unrelated to the topic. |
| two-dice | 46 | 3 | 3 | 3 | 3 | 2 | 2 | 4 | It is a generic bar chart with a plain gradient backdrop and a floating '6 + 6' card, with no dice illustrated, so it does not read as a two-dice scene and the small axis and bar labels are cramped. |
| bubble-sort | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | The scene is just six identical green bars on a generic gradient backdrop with no hero object or topic-specific illustration, and the small value labels and the tiny pass caption are hard to read on a sideways phone. |
| bfs | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The graph is a small cluster of tiny boxes and thin lines on the left, with a small queue label and info card floating in a mostly empty stage and a generic starry or gradient backdrop that has nothing to do with graph traversal. |
| supply-demand | 36 | 3 | 2 | 1 | 3 | 2 | 2 | 4 | It is a plain line chart with thin curves and a small equilibrium dot on a generic gradient backdrop, with no illustrated hero subject, depth or topic-specific setting. |
| korean-blocks | 25 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | The scene is two small blobs of tiny dots with small labels on a mostly empty generic starry backdrop, and the Korean glyphs render as missing-character boxes, so the syllable blocks 한 and 글 are never actually shown or assembled. |
| sentence-tree | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | It is a plain tree diagram of small pill labels and thin lines with a generic gradient backdrop (starry night or pale sky) and a lot of empty space, with no illustrated hero subject and small text on the phrase labels. |
| octave | 43 | 3 | 3 | 2 | 3 | 3 | 2 | 3 | It is a flat, generic chart with thin lines and small axis text on a plain gradient backdrop, so there is no hero illustration (such as a tuning fork, string or speaker) or topic-specific setting, and the labels sit awkwardly close to the waves. |
| water-cycle | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | No single hero subject: the cloud, mountain, sea and river drop are all similar in weight and spread out with thin arrows, and the labels are small, so the scene reads as a generic diagram rather than a rich illustration. |
| git-branch | 29 | 2 | 2 | 2 | 3 | 2 | 1 | 3 | It is a plain diagram of small commit dots and thin lines on a generic gradient backdrop with no illustration or setting tied to git, leaving the stage mostly empty and no clear hero object. |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **heart**, attempt 1:
  - Step 1: The link from "lv" to "body" runs through "rv". Move "rv" off the line between them, or bend the link.
  - Step 1: The label "pulmonary veins" of the link from "lungs" to "la" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: Things "ra" and "rv" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "la" and "lv" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The label "pulmonary artery" of the link from "rv" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **heart**, attempt 2:
  - Step 1: Things "ra" and "rv" overlap. Move them further apart.
  - Step 1: Things "la" and "lv" overlap. Move them further apart.
  - Step 2: Things "ra" and "rv" overlap. Move them further apart.
  - Step 2: Things "la" and "lv" overlap. Move them further apart.
  - Step 3: Things "ra" and "rv" overlap. Move them further apart.
- **water-molecule**, attempt 1:
  - Step 3: The caption "Oxygen pulls shared electrons toward itself, leaving it slightly negative and the hydrogens slightly positive. The bent shape keeps these charges from cancelling, so water is polar." has 181 characters; keep it to 180 or shorten it.
- **sentence-tree**, attempt 1:
  - Step 3: Text "Sentence" and text "S" overlap by 9 x 3 units. Move one of them.
  - Step 3: Text "Noun phrase" and text "NP" overlap by 21 x 3 units. Move one of them.
  - Step 3: Text "Verb phrase" and text "VP" overlap by 20 x 3 units. Move one of them.
  - Step 3: Text "The" and text "Det" overlap by 26 x 3 units. Move one of them.
  - Step 3: Text "cat" and text "N" overlap by 12 x 3 units. Move one of them.
- **octave**, attempt 1:
  - Step 1: The label "Yours" of line "yours" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **octave**, attempt 2:
  - Step 2: The label "You" of line "yours" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "You" of line "yours" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **water-cycle**, attempt 1:
  - Step 1: The label "flows back" of the link from "river" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "flows back" of the link from "river" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "flows back" of the link from "river" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "flows back" of the link from "river" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
