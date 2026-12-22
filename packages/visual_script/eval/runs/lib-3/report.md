# Visual eval: lib-3

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 12 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame**, search included (passing): median 26.5 s, worst 39.5 s; all requests: median 26.6 s, worst 46.3 s
- **Model call** (with its search turns): median 18.1 s, worst 32.0 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 9 of 20, used in 6 of those; 48 ms median, 71 ms worst
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 6 of 20 (look median 54); fallback to basic parts: 14 (look median 39)
- **Lines written** (final attempt): median 53
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 43, lowest 32, highest 57

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 6 of 11
- **Passing after one repair**: 9 of 11
- **Time to first frame**, search included (passing): median 25.0 s, worst 36.0 s; all requests: median 27.2 s, worst 52.4 s
- **Model call** (with its search turns): median 16.7 s, worst 37.1 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 4 of 11, used in 2 of those; 48 ms median, 105 ms worst
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 2 of 11 (look median 46); fallback to basic parts: 9 (look median 32)
- **Lines written** (final attempt): median 44
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 36, lowest 29, highest 50

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no |  (46 ms) |  | fail | fail | 36 | 18.1 + 10.0 | 836 + 123 | 395 + 14 | 0 + 0 | 0 + 0 | 29.5 | 50 / 50 |
| circuit | seen | no |  (48 ms) |  | fail | pass | 46 | 22.4 + 10.5 | 82 + 98 | 25 + 4 | 204 + 109 | 62 + 15 | 33.6 | 56 / 55 |
| tcp-handshake | seen | no |  (67 ms) |  | pass | - | 43 | 13.2 | 85 | 5 | 127 | 21 | 13.5 | 42 |
| animal-cell | seen | no | neuron 0.38 (65 ms) |  | pass | - | 46 | 13.0 | 48 | 12 | 238 | 25 | 13.4 | 29 |
| heart | seen | yes | human-heart 0.54 (45 ms) |  | pass | - | 54 | 21.8 | 65 | 13 | 227 | 21 | 22.2 | 56 |
| water-molecule | seen | yes | water-molecule 0.73 (50 ms) |  | pass | - | 57 | 11.3 | 52 | 3 | 154 | 11 | 11.6 | 43 |
| methane-combustion | seen | no | reaction-equation 0.48, water-molecule 0.37 (45 ms) |  | pass | - | 36 | 23.8 | 93 | 362 | 106 | 21 | 24.5 | 53 |
| ww2-timeline | seen | no |  (50 ms) |  | fail | fail | 32 | 29.0 + 17.0 | 99 + 55 | 22 + 5 | 0 + 0 | 0 + 0 | 46.3 | 53 / 53 |
| silk-road | seen | yes | laden-camel 0.47, world-map-continents 0.34 (47 ms) |  | fail | pass | 54 | 24.9 + 8.3 | 44 + 45 | 5 + 4 | 0 + 211 | 0 + 15 | 33.6 | 57 / 57 |
| quadratic | seen | no |  (50 ms) |  | fail | pass | 39 | 16.3 + 10.4 | 87 + 112 | 342 + 17 | 0 + 108 | 0 + 21 | 27.5 | 70 / 71 |
| pythagoras | seen | no |  (48 ms) |  | pass | - | 36 | 27.5 | 107 | 12 | 132 | 43 | 27.8 | 64 |
| two-dice | seen | no |  (55 ms) |  | pass | - | 50 | 21.5 | 128 | 357 | 466 | 16 | 22.5 | 56 |
| bubble-sort | seen | yes | sorted-bookshelf 0.34 (46 ms) |  | pass | - | 43 | 28.3 | 65 | 6 | 263 | 11 | 28.7 | 62 |
| bfs | seen | no | maze-grid 0.43 (49 ms) |  | fail | pass | 36 | 32.0 + 7.1 | 69 + 63 | 16 + 6 | 0 + 201 | 0 + 12 | 39.5 | 58 / 50 |
| supply-demand | seen | no |  (35 ms) |  | pass | - | 39 | 16.6 | 52 | 10 | 90 | 14 | 16.8 | 45 |
| korean-blocks | seen | yes | hanzi-character-scroll 0.35, letter-tile-rack 0.33 (44 ms) |  | pass | - | 36 | 20.7 | 69 | 4 | 81 | 7 | 20.9 | 51 |
| sentence-tree | seen | no |  (38 ms) |  | pass | - | 43 | 25.9 | 63 | 327 | 101 | 9 | 26.5 | 52 |
| octave | seen | yes | tuning-fork 0.42, acoustic-guitar 0.37 (46 ms) |  | fail | pass | 46 | 21.5 + 9.5 | 40 + 41 | 33 + 21 | 0 + 105 | 0 + 14 | 31.3 | 49 / 49 |
| water-cycle | seen | no |  (53 ms) |  | pass | - | 43 | 13.1 | 48 | 5 | 90 | 13 | 13.3 | 38 |
| git-branch | seen | no |  (71 ms) |  | fail | pass | 39 | 18.1 + 8.1 | 50 + 46 | 5 + 2 | 88 + 85 | 10 + 7 | 26.6 | 55 / 55 |
| photosynthesis | held-out | no | reaction-equation 0.36 (48 ms) |  | pass | - | 43 | 16.6 | 58 | 10 | 72 | 10 | 16.8 | 39 |
| eye-focus | held-out | yes | human-eye 0.62 (39 ms) |  | pass | - | 46 | 20.6 | 38 | 3 | 63 | 16 | 20.7 | 41 |
| lever | held-out | no | balance-scale 0.45, piano-key-action 0.41, pendulum-clock-movement 0.38 (40 ms) |  | pass | - | 32 | 27.8 | 34 | 5 | 118 | 30 | 28.0 | 44 |
| dns-lookup | held-out | no |  (83 ms) |  | pass | - | 32 | 27.4 | 56 | 6 | 168 | 13 | 27.7 | 58 |
| epidemic | held-out | no |  (51 ms) |  | pass | - | 29 | 16.4 | 92 | 1055 | 143 | 11 | 17.8 | 74 |
| moon-phases | held-out | no |  (48 ms) |  | fail | pass | 50 | 16.0 + 19.7 | 42 + 34 | 7 + 5 | 0 + 129 | 0 + 10 | 36.0 | 39 / 39 |
| binary-search | held-out | no |  (38 ms) |  | fail | pass | 32 | 18.4 + 6.3 | 52 + 39 | 14 + 3 | 84 + 74 | 10 + 8 | 25.0 | 38 / 37 |
| french-revolution | held-out | no |  (59 ms) |  | fail | fail | 46 | 15.6 + 11.3 | 50 + 43 | 5 + 5 | 0 + 0 | 0 + 0 | 27.2 | 46 / 45 |
| spanish-verbs | held-out | no |  (45 ms) |  | pass | - | 32 | 16.7 | 43 | 330 | 201 | 19 | 17.4 | 43 |
| doppler | held-out | yes | tuning-fork 0.39 (47 ms) |  | fail | pass | 39 | 19.2 + 8.8 | 44 + 44 | 16 + 2 | 0 + 91 | 0 + 14 | 28.2 | 56 / 56 |
| magellan | held-out | no |  (105 ms) |  | fail | fail | 36 | 37.1 + 15.1 | 95 + 56 | 11 + 5 | 0 + 0 | 0 + 0 | 52.4 | 67 / 67 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 36 | 2 | 2 | 2 | 3 | 2 | 3 | 3 | The ball is a tiny dot with a thin arrow on a mostly empty plot, with no cannon, visible trajectory arc or landing marker, so it reads as a generic chart rather than a full illustration of projectile motion. |
| circuit | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The circuit is drawn as thin lines with small dots and a modest bulb, with an awkward battery/wire junction and a nearly invisible switch, so it reads as a generic diagram rather than a rich bench illustration. |
| tcp-handshake | 43 | 2 | 3 | 3 | 4 | 2 | 2 | 3 | The laptop and server are small, generic icons joined by two thin arrows in a mostly empty stage with a city skyline unrelated to TCP, so nothing shows the SYN, SYN-ACK and ACK packets or a handshake and the scene reads as a generic diagram. |
| animal-cell | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | The cell is a flat, generic blob with small organelles of similar weight, so there is no clear hero for the highlighted Golgi apparatus, which is tiny and its label crowds the mitochondrion below it. |
| heart | 54 | 3 | 4 | 3 | 3 | 4 | 2 | 3 | The backdrop is a generic dark/pink field with blurred blobs rather than an inside-the-body setting, and the heart is modest in size with small labels, thin arrows that cross the heart, and a figure and lungs that feel tiny and disconnected from it. |
| water-molecule | 57 | 3 | 4 | 4 | 3 | 4 | 2 | 3 | The molecule sits small in the middle of a generic tiled lab wall, with small labels and tiny partial-charge icons floating away from the atoms and a connector line crossing the oxygen, so the setting and layout feel weak. |
| methane-combustion | 36 | 2 | 2 | 2 | 3 | 3 | 2 | 3 | The scene shows only the products as small ball-and-stick molecules floating in a mostly empty generic brick-wall backdrop, with no hero subject, little depth or glow, and no visible reactants or bond-breaking, so it reads as a plain diagram rather than a full illustration. |
| ww2-timeline | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a handful of small blob outlines and icons scattered over a faint generic map, with no clear hero subject, tiny abstract shapes that don't read as France, Germany or Poland, and a timeline that is a thin line with small labels. |
| silk-road | 54 | 3 | 2 | 3 | 4 | 3 | 4 | 3 | The scene is a generic world map where the Silk Road route and its cities are barely visible, with only a faint highlighted blob around Constantinople and a tiny 'silk' label, so there is no clear hero subject and the map sits inside a framed panel with a lot of empty space around it. |
| quadratic | 39 | 4 | 2 | 2 | 3 | 3 | 2 | 2 | The curve is clipped into a flat line at y=10 on the right (a clear rendering glitch), and the generic gradient backdrop plus small thin-line graph with tiny tick labels give little depth, a weak hero, or a topic-specific setting. |
| pythagoras | 36 | 2 | 3 | 2 | 3 | 3 | 2 | 2 | The scene is a plain flat diagram with thin outlines on a generic gradient backdrop, and the overlapping square edges, the cramped 'right angle' label crossing the b² square, and the small axis text make it look unfinished rather than illustrated. |
| two-dice | 50 | 3 | 3 | 3 | 4 | 2 | 2 | 4 | The scene is a plain bar chart with a small '6 + 6' card on a generic gradient backdrop, with no dice or other illustration of the topic and a large empty area on the right and in the middle. |
| bubble-sort | 43 | 2 | 3 | 3 | 3 | 3 | 2 | 3 | The bookshelf is small and disconnected from the bar chart, the scene leaves large empty areas, and the generic gradient backdrop plus small value labels keep it from feeling like a full illustration of sorting. |
| bfs | 36 | 2 | 2 | 2 | 3 | 2 | 2 | 4 | It is a generic small-node graph diagram on a plain starry or sky backdrop with thin lines and no hero subject, so nothing about it feels illustrated for breadth first search, and the right third of the stage is mostly empty. |
| supply-demand | 39 | 3 | 2 | 2 | 3 | 2 | 2 | 4 | It is a standard plain chart with thin lines, a small equilibrium dot and a generic gradient backdrop, so there is no hero illustration or topic-specific setting and the axis and curve labels are small. |
| korean-blocks | 36 | 3 | 2 | 3 | 2 | 3 | 2 | 2 | The six identical blank tiles up top and the tiny jamo labels connected by long crossing leader lines make the letters-to-block idea hard to read, with no clear hero object, a generic backdrop, and a leader line cutting through the tiles. |
| sentence-tree | 43 | 3 | 2 | 2 | 4 | 3 | 2 | 3 | The tree is a set of equal-weight small boxes joined by thin lines on a generic gradient backdrop with no hero subject, and the NP object node crowds the VP link and sits awkwardly off the tree's symmetry. |
| octave | 46 | 3 | 3 | 3 | 3 | 3 | 2 | 3 | The tuning fork is small and tucked at the left, the chart and stats panel use thin lines and small labels, and the generic starry or pastel backdrop does little to suggest sound, so the scene feels like a standard diagram and only one 440 Hz wave is shown without the 880 Hz comparison. |
| water-cycle | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The river is a tiny stub with a small dot at the mountain base, so the runoff stage the scene is meant to teach barely reads, and the rain arrow is a short stray mark that doesn't connect cloud to mountain, with the sea outline overlapping the mountain and the labels cramped and small. |
| git-branch | 39 | 2 | 2 | 2 | 3 | 3 | 2 | 4 | The commit graph is a small, generic node-and-arrow diagram with tiny labels and no clear hero, floating on a plain gradient backdrop with large empty areas and little depth. |
| photosynthesis | 43 | 2 | 3 | 3 | 3 | 3 | 3 | 2 | The scene is sparse with small, scattered elements (tiny sugar and oxygen marks, a generic leaf shape) in lots of empty space, and the large white carbon dioxide cloud overlaps the tree and hill edge while the generic hills backdrop adds little to the photosynthesis story. |
| eye-focus | 46 | 2 | 3 | 3 | 3 | 4 | 2 | 3 | The eye is small in the middle of a mostly empty stage with a generic starry/sky backdrop, and the faint thin rays, tiny dots, and the long dashed arrow from a distant object leave the scene feeling sparse and the eye's interior details hard to read. |
| lever | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The lever is just a thin line with small dots on a generic grid backdrop, with no fulcrum triangle, load object or illustrated setting, so it reads as a plain diagram rather than a real lever scene. |
| dns-lookup | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a generic diagram of small server icons and thin arrows spread across a stock city skyline, with no hero subject and a setting unrelated to DNS, plus the '.com server' and 'Name server' labels crowd each other. |
| epidemic | 29 | 3 | 2 | 1 | 3 | 2 | 1 | 3 | It is a plain line chart with thin curves and a generic gradient backdrop (starry night, soft sky by day), with no illustrated people, crowd or place to show the epidemic, so depth, fit and setting are weak. |
| moon-phases | 50 | 2 | 3 | 3 | 4 | 3 | 3 | 3 | The Sun, Earth and Moon are small, widely spaced objects on a mostly empty stage (with the Moon tiny and its orbit not drawn), so the scene reads as a sparse diagram rather than a full illustration, and the 'Seen from Earth' callout floats disconnected from the Moon it describes. |
| binary-search | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a small row of tiny number chips floating in a mostly empty generic gradient backdrop, with no hero object and nothing that illustrates the search itself beyond a faint highlight on the found value. |
| french-revolution | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The scene is a scatter of loosely related floating icons (flag, scroll, cannon, document) with overlapping or ambiguous labels like 'Republic'/'Napoleon' and 'Fort'/'Rights' placed apart from their objects, and the timeline text is tiny, so it feels cluttered and unpolished rather than a cohesive illustration of the Revolution. |
| spanish-verbs | 32 | 2 | 2 | 2 | 3 | 1 | 2 | 4 | It is a generic box-and-arrow diagram on a plain gradient backdrop with no illustration of speaking or Spanish, small cards leave large empty areas, and the three boxes have similar weight so no hero stands out. |
| doppler | 39 | 2 | 3 | 3 | 3 | 2 | 3 | 2 | The siren is drawn as a small tuning fork on a wooden box rather than an ambulance, with no visible wave fronts bunching or stretching, so the scene doesn't convey the Doppler effect and leaves the stage largely empty with a stray vertical line and an unclear dashed arrow. |
| magellan | 36 | 3 | 2 | 2 | 4 | 2 | 2 | 2 | The scene is a generic diagram of label boxes and thin arrows over a faint map backdrop, with no ships, coastlines or recognisable route, and the overlapping labels, crossing arrows and cramped castle make it look crude and not clearly about Magellan's voyage. |

## Failures

- **projectile**, attempt 1:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **projectile**, attempt 2:
  - Step 1: The label "Ball" of dot "ball" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **circuit**, attempt 1:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **ww2-timeline**, attempt 1:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: Things "nor" and "berlin" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The label "Soviet Union" of blob "su" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Stalingrad" of prop "stal" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Berlin" of prop "berlin" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **ww2-timeline**, attempt 2:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The label "Germany" of blob "de" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Poland" of blob "pl" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "USSR" of blob "su" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Berlin" of prop "berlin" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **silk-road**, attempt 1:
  - Step 1: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "to Constantinople" of the link from "w.middle-east" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "to Constantinople" of the link from "w.middle-east" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **quadratic**, attempt 1:
  - Step 1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 2: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 3: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 1 with a = -1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
  - Step 2 with a = -1: frame threw: frame: dart_eval runtime exception: type 'int' is not a subtype of type 'double' #0      clampY (your file) (guest) #1      frame (your file) (guest) #0      TypedInterop.throwTypeError (package:dart_eval/src/eval/runtime/typed/typed_interop.dart:43:5) #1      TypedMachine._dispatchCold (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1882:26) #2      TypedMachine._dispatch (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:1638:15) #3      TypedMachine._drive (package:dart_eval/src/eval/runtime/typed/typed_machine.g.dart:171:16) #4      TypedMachine.runEntry (package:dart_e...
- **bfs**, attempt 1:
  - Step 1: The label "Explores in rings" of subject "m" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Explores in rings" of subject "m" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Explores in rings" of subject "m" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Explores in rings" of subject "m" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Explores in rings" of subject "m" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **octave**, attempt 1:
  - Step 1: The label "Tuning fork" of subject "t" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Tuning fork" of subject "t" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "880 Hz" of line "wave" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "440 Hz" of line "wave" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Tuning fork" of subject "t" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **git-branch**, attempt 1:
  - Step 4: Text "M" and text "merge" overlap by 13 x 3 units. Move one of them.
- **moon-phases**, attempt 1:
  - Step 1: The link from "sun" to "earth" runs through "moon". Move "moon" off the line between them, or bend the link.
- **binary-search**, attempt 1:
  - Step 1: Text "3" and text "index 0" overlap by 8 x 3 units. Move one of them.
  - Step 1: Text "index 0" and text "index 1" overlap by 14 x 19 units. Move one of them.
  - Step 1: Text "8" and text "index 1" overlap by 9 x 3 units. Move one of them.
  - Step 1: Text "index 1" and text "index 2" overlap by 14 x 19 units. Move one of them.
  - Step 1: Text "12" and text "index 2" overlap by 16 x 3 units. Move one of them.
- **french-revolution**, attempt 1:
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The label "Bastille" of prop "castle" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Suspects law" of prop "document" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Napoleon" of prop "cannon" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
- **french-revolution**, attempt 2:
  - Step 1: The label "Republic" of prop "flag" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Terror" of span "terror" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **doppler**, attempt 1:
  - Step 2: Things "siren" and "ear" overlap. Move them further apart (their "at" values are too close).
  - Step 2: The label "sound" of the link from "siren" to "ear" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 1:
  - Step 1: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 1: The label "South Atlantic" of the link from "brazil" to "strait" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Strait" of the link from "strait" to "pacific" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Indian Ocean" of the link from "phil" to "cape" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
- **magellan**, attempt 2:
  - Step 1: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 2: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 3: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 4: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 5: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
