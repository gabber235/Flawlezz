# Visual eval: lib-0-held-out

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: off

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 2 of 11
- **Passing after one repair**: 8 of 11
- **Time to first frame**, search included (passing): median 26.7 s, worst 37.0 s; all requests: median 26.7 s, worst 37.0 s
- **Model call** (with its search turns): median 15.3 s, worst 35.7 s
- **Lines written** (final attempt): median 50
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 32, lowest 21, highest 54

![Contact sheet](sheet-held-out.png)

Time to first frame adds the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| photosynthesis | held-out | no |  | fail | pass | 46 | 15.3 + 7.7 | 958 + 169 | 493 + 503 | 0 + 265 | 0 + 267 | 25.7 | 47 / 47 |
| eye-focus | held-out | no |  | pass | - | 32 | 35.7 | 187 | 459 | 176 | 424 | 37.0 | 59 |
| lever | held-out | no |  | fail | pass | 21 | 25.4 + 9.2 | 138 + 70 | 369 + 6 | 0 + 165 | 0 + 51 | 35.5 | 56 / 56 |
| dns-lookup | held-out | no |  | fail | pass | 32 | 17.4 + 6.9 | 81 + 70 | 372 + 6 | 0 + 140 | 0 + 20 | 25.0 | 57 / 57 |
| epidemic | held-out | no |  | fail | pass | 39 | 16.8 + 9.3 | 110 + 71 | 143 + 52 | 0 + 162 | 0 + 21 | 26.7 | 66 / 66 |
| moon-phases | held-out | no |  | fail | pass | 43 | 12.6 + 8.5 | 76 + 70 | 6 + 3 | 0 + 218 | 0 + 22 | 21.5 | 32 / 32 |
| binary-search | held-out | no |  | fail | pass | 32 | 15.7 + 6.5 | 89 + 65 | 393 + 26 | 114 + 87 | 27 + 22 | 23.0 | 47 / 46 |
| french-revolution | held-out | no |  | fail | fail | 46 | 13.6 + 10.5 | 50 + 50 | 28 + 5 | 0 + 0 | 0 + 0 | 24.2 | 51 / 47 |
| spanish-verbs | held-out | no |  | fail | fail | 21 | 15.6 + 12.5 | 64 + 51 | 340 + 11 | 0 + 0 | 0 + 0 | 28.6 | 43 / 43 |
| doppler | held-out | no |  | pass | - | 54 | 31.0 | 52 | 41 | 139 | 16 | 31.2 | 50 |
| magellan | held-out | no |  | fail | fail | 32 | 19.6 + 16.7 | 102 + 56 | 32 + 7 | 0 + 0 | 0 + 0 | 36.5 | 58 / 58 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| photosynthesis | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The CO2 cloud and the O2 cloud are plain white blobs with cramped, overlapping 'CO₂ / Water' labels that sit on top of the water drop, so the inputs are hard to tell apart and the scene reads as a generic diagram rather than a real leaf illustration. |
| eye-focus | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a generic plot-style diagram with a thin-outline lens ellipse, small dots and axes on a mostly empty grid, with no eye, cornea or retina illustration, so the topic is not recognisable from the picture and the bokeh backdrop is unrelated to the eye. |
| lever | 21 | 2 | 2 | 1 | 3 | 2 | 1 | 2 | The scene is a flat thin-line chart with a tiny fulcrum and a bare plank (no illustrated load, seesaw or lever object) on a generic gradient backdrop, plus a stray dashed 'Effort arm' line floating at height 4 that doesn't connect to anything. |
| dns-lookup | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a generic diagram of small icons joined by thin arrows over a city skyline that has nothing to do with DNS, with no single hero subject and the 'Name server' label overlapping the server icon and the skyline. |
| epidemic | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | The scene is a generic line chart over a stock city skyline that has nothing to do with epidemics, with thin curves, small axis text and no illustrated people or hero object, so it reads as a plain diagram. |
| moon-phases | 43 | 2 | 3 | 3 | 3 | 3 | 3 | 2 | The scene is small and sparse with large empty areas, the Moon is a tiny, plain disc that doesn't show the phase (no lit/dark half), and the Moon sits awkwardly below Earth, so the key lesson isn't visible or well illustrated. |
| binary-search | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a single thin row of small identical number bubbles in the middle of a mostly empty generic backdrop, with no hero object, no visible halving of the range, and a small side panel, so it reads as a plain diagram rather than an illustration. |
| french-revolution | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The timeline, its labels and the Bastille marker are tiny and cramped at the bottom, with the 'Bastille' label and pin overlapping the 1790 tick and the Constituent/Convention/Directory pills crowding each other, while the castle is a simple flat shape in a generic city skyline that barely suggests a fortress or the Revolution. |
| spanish-verbs | 21 | 2 | 2 | 2 | 2 | 1 | 2 | 2 | The scene is a generic node-and-arrow diagram with tiny, overlapping labels ("nosotros" and "vosotros" collide with neighbouring chips) and nothing that illustrates speaking or the Spanish language, leaving the stage mostly empty. |
| doppler | 54 | 3 | 3 | 3 | 4 | 3 | 3 | 3 | The scene is a plain concentric-ring diagram with two small dots and no ambulance illustration, so the subject isn't recognisable as an ambulance and the rings sit in a generic hill/sky or night backdrop, with the listener label overlapping a ring and the grid/axes adding clutter. |
| magellan | 32 | 3 | 2 | 2 | 3 | 2 | 2 | 2 | The scene is a generic node-and-arrow diagram with no hero subject (no ship or globe), crossing arrows that tangle around the label boxes, labels that collide with lines, and a faint map backdrop that barely reads as a voyage across oceans. |

## Failures

- **photosynthesis**, attempt 1:
  - Step 1: The label "Water from roots" of prop "water" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "CO₂" of the link from "co2" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "water" of the link from "water" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Water from roots" of prop "water" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "CO₂" of the link from "co2" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **lever**, attempt 1:
  - Step 2: The label "Plank" of line "plank" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Load arm" of line "loadArm" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Plank" of line "plank" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Load arm" of line "loadArm" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Plank" of line "plank" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **dns-lookup**, attempt 1:
  - Step 1: The label "Site's name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Site's name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Site's name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Site's name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **epidemic**, attempt 1:
  - Step 1: The label "Recovered" of line "r" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **moon-phases**, attempt 1:
  - Step 1: The link from "sun" to "earth" runs through "moon". Move "moon" off the line between them, or bend the link.
- **binary-search**, attempt 1:
  - Step 1: Text "2" and text "i=0" overlap by 8 x 3 units. Move one of them.
  - Step 1: Text "5" and text "i=1" overlap by 9 x 3 units. Move one of them.
  - Step 1: Text "8" and text "i=2" overlap by 9 x 3 units. Move one of them.
  - Step 1: Text "12" and text "i=3" overlap by 16 x 3 units. Move one of them.
  - Step 1: Text "16" and text "i=4" overlap by 16 x 3 units. Move one of them.
- **french-revolution**, attempt 1:
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Terror" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **french-revolution**, attempt 2:
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 3: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "Terror" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 5: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **spanish-verbs**, attempt 1:
  - Step 1: The link from "stem" to "e5" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 1: The link from "e5" to "word" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 2: The link from "stem" to "e5" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 2: The link from "e5" to "word" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 3: The link from "stem" to "e4" runs through "e3". Move "e3" off the line between them, or bend the link.
- **spanish-verbs**, attempt 2:
  - Step 1: The link from "stem" to "e5" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 1: The link from "e5" to "word" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 2: The link from "stem" to "e5" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 2: The link from "e5" to "word" runs through "e4". Move "e4" off the line between them, or bend the link.
  - Step 4: The link from "stem" to "e5" runs through "e4". Move "e4" off the line between them, or bend the link.
- **magellan**, attempt 1:
  - Step 1: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 1: The label "South America" of the link from "rio" to "strait" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Home" of the link from "cape" to "spain" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 2: The label "South America" of the link from "rio" to "strait" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 2:
  - Step 1: The link from "cape" to "spain" runs through "rio". Move "rio" off the line between them, or bend the link.
  - Step 1: The label "South America" of the link from "rio" to "strait" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The link from "cape" to "spain" runs through "rio". Move "rio" off the line between them, or bend the link.
  - Step 2: The label "South America" of the link from "rio" to "strait" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The link from "cape" to "spain" runs through "rio". Move "rio" off the line between them, or bend the link.
