# Visual eval: lib-2

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 14 of 20
- **Passing after one repair**: 18 of 20
- **Time to first frame**, search included (passing): median 20.3 s, worst 34.8 s; all requests: median 20.7 s, worst 34.8 s
- **Model call** (with its search turns): median 17.9 s, worst 32.2 s
- **Search**: 20 of 20 searched, 21 searches; search tool time per request 0.19 ms at most
- **Library used** in the final visual: 5 of 20 (look median 50); fallback to basic parts: 15 (look median 39)
- **Lines written** (final attempt): median 46
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 32, highest 61

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 5 of 11
- **Passing after one repair**: 8 of 11
- **Time to first frame**, search included (passing): median 23.9 s, worst 37.9 s; all requests: median 24.5 s, worst 37.9 s
- **Model call** (with its search turns): median 17.1 s, worst 28.2 s
- **Search**: 11 of 11 searched, 12 searches; search tool time per request 0.18 ms at most
- **Library used** in the final visual: 3 of 11 (look median 46); fallback to basic parts: 8 (look median 39)
- **Lines written** (final attempt): median 47
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 25, highest 46

![Contact sheet](sheet-held-out.png)

Time to first frame adds the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no | "cannon ball projectile" (caffeine-molecule, water-molecule) | pass | - | 39 | 18.9 | 981 | 385 | 156 | 290 | 20.7 | 53 |
| circuit | seen | no | "electric circuit battery bulb" (telephone-switchboard, hourglass) | fail | fail | 43 | 19.4 + 13.0 | 162 + 107 | 341 + 21 | 206 + 306 | 124 + 22 | 33.6 | 44 / 44 |
| tcp-handshake | seen | no | "TCP handshake network" (mycorrhizal-soil-slab, water-tower) | pass | - | 36 | 10.4 | 181 | 9 | 171 | 19 | 10.7 | 52 |
| animal-cell | seen | no | "animal cell organelles" (laden-camel, neuron) | pass | - | 39 | 10.5 | 91 | 9 | 297 | 55 | 10.9 | 28 |
| heart | seen | yes | "human heart blood flow" (human-heart, human-eye); "human heart anatomy" (human-heart, human-eye) | fail | pass | 57 | 23.8 + 10.5 | 62 + 53 | 21 + 8 | 0 + 227 | 0 + 28 | 34.7 | 75 / 75 |
| water-molecule | seen | yes | "water molecule" (water-molecule, caffeine-molecule) | pass | - | 61 | 11.0 | 60 | 5 | 212 | 13 | 11.3 | 32 |
| methane-combustion | seen | no | "methane burning flame" (hot-air-balloon) | pass | - | 39 | 27.8 | 133 | 297 | 128 | 25 | 28.4 | 64 |
| ww2-timeline | seen | yes | "second world war timeline" (world-map-continents, neuron) | fail | fail | 36 | 20.7 + 7.2 | 74 + 53 | 410 + 6 | 0 + 0 | 0 + 0 | 28.5 | 51 / 50 |
| silk-road | seen | yes | "silk road caravan" (laden-camel, town-street-plan) | pass | - | 50 | 17.9 | 233 | 27 | 396 | 34 | 18.6 | 43 |
| quadratic | seen | no | "parabola graph vertex" (maze-grid) | pass | - | 43 | 32.2 | 153 | 503 | 125 | 14 | 33.0 | 74 |
| pythagoras | seen | no | "right triangle squares" (galton-board, town-street-plan) | pass | - | 32 | 18.7 | 84 | 19 | 391 | 196 | 19.4 | 42 |
| two-dice | seen | no | "two dice sum" (balance-scale, sorted-bookshelf) | pass | - | - | 17.2 | 100 | 25 | 426 | 16 | 17.8 | 41 |
| bubble-sort | seen | no | "bubble sort numbers" (fan-of-playing-cards, sorted-bookshelf) | pass | - | 43 | 27.4 | 62 | 8 | 260 | 20 | 27.8 | 57 |
| bfs | seen | no | "graph breadth first search" (maze-grid, sorted-bookshelf) | pass | - | 32 | 19.9 | 129 | 12 | 240 | 18 | 20.3 | 65 |
| supply-demand | seen | no | "supply demand equilibrium" (water-tower, balance-scale) | fail | pass | 43 | 20.9 + 10.1 | 66 + 61 | 9 + 5 | 0 + 67 | 0 + 15 | 31.3 | 48 / 48 |
| korean-blocks | seen | no | "hangul syllable blocks" (enzyme-and-substrate, town-street-plan) | fail | pass | 32 | 25.1 + 9.3 | 106 + 53 | 19 + 1 | 131 + 101 | 21 + 11 | 34.8 | 39 / 38 |
| sentence-tree | seen | no | "sentence parse tree" (dictionary-entry-open, mycorrhizal-soil-slab) | fail | pass | 32 | 16.6 + 9.7 | 59 + 52 | 13 + 3 | 155 + 133 | 19 + 9 | 26.8 | 45 / 45 |
| octave | seen | yes | "tuning fork sound" (tuning-fork, acoustic-guitar) | pass | - | 43 | 19.3 | 50 | 6 | 84 | 14 | 19.5 | 46 |
| water-cycle | seen | no | "water cycle" (rain-gauge, water-tower) | pass | - | 43 | 13.8 | 42 | 5 | 88 | 17 | 13.9 | 41 |
| git-branch | seen | no | "git branch merge" (river-delta, neuron) | pass | - | 39 | 15.3 | 59 | 6 | 122 | 13 | 15.5 | 42 |
| photosynthesis | held-out | no | "leaf photosynthesis" (reaction-equation, mycorrhizal-soil-slab) | fail | pass | 46 | 14.5 + 6.4 | 59 + 48 | 8 + 3 | 0 + 89 | 0 + 12 | 21.1 | 43 / 43 |
| eye-focus | held-out | yes | "human eye lens focus" (human-eye, human-heart) | pass | - | 46 | 23.7 | 48 | 9 | 84 | 26 | 23.9 | 50 |
| lever | held-out | no | "lever fulcrum plank" (piano-key-action, balance-scale) | pass | - | 32 | 25.3 | 45 | 5 | 87 | 33 | 25.5 | 45 |
| dns-lookup | held-out | no | "DNS lookup resolver" () | fail | fail | 25 | 18.1 + 6.3 | 73 + 44 | 7 + 10 | 0 + 0 | 0 + 0 | 24.5 | 47 / 47 |
| epidemic | held-out | no | "epidemic spread infection" (tuning-fork, river-delta) | fail | pass | 39 | 17.2 + 16.0 | 70 + 61 | 55 + 36 | 0 + 115 | 0 + 12 | 33.6 | 59 / 61 |
| moon-phases | held-out | no | "moon phases orbit sun earth" (magnetic-compass, globe-on-stand) | pass | - | 39 | 13.0 | 58 | 3 | 137 | 12 | 13.2 | 34 |
| binary-search | held-out | yes | "binary search array" (sorted-bookshelf, maze-grid) | pass | - | 39 | 19.7 | 60 | 661 | 82 | 13 | 20.5 | 48 |
| french-revolution | held-out | no | "storming Bastille revolution" (pendulum-clock-movement) | fail | fail | 43 | 20.1 + 12.7 | 44 + 36 | 5 + 3 | 0 + 0 | 0 + 0 | 33.0 | 45 / 43 |
| spanish-verbs | held-out | no | "verb conjugation language" (dictionary-entry-open, pizza-fractions) | pass | - | 32 | 17.1 | 40 | 6 | 157 | 12 | 17.4 | 44 |
| doppler | held-out | no | "ambulance siren sound" (gramophone, loudspeaker-cutaway) | fail | pass | 32 | 28.2 + 9.4 | 45 + 40 | 23 + 11 | 0 + 74 | 0 + 11 | 37.9 | 52 / 52 |
| magellan | held-out | yes | "globe voyage ship" (globe-on-stand, world-map-continents); "world map continents" (world-map-continents, globe-on-stand) | fail | fail | 46 | 20.4 + 9.7 | 40 + 36 | 324 + 4 | 0 + 0 | 0 + 0 | 30.5 | 44 / 48 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 39 | 3 | 2 | 2 | 3 | 2 | 3 | 3 | The scene is a plain chart with a thin arc and a tiny ball and no cannon or launcher, so the subject is hard to recognise and the labels (Path, Landing, Ball) float loosely over the hills with the ball marooned at the ground line. |
| circuit | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The circuit is a sparse triangle of thin lines with small components (tiny switch and resistor, battery partly overlapping the bench edge and left corner) and no single hero object, so the loop looks disconnected, with wires ending short of the switch and resistor and floating gaps between parts. |
| tcp-handshake | 36 | 2 | 2 | 3 | 3 | 2 | 2 | 3 | The laptop and server are small icons with a single thin arrow between them over a generic city skyline, so the handshake itself (SYN, SYN-ACK, ACK) is not illustrated and the scene feels like a plain diagram rather than a rich illustration. |
| animal-cell | 39 | 3 | 2 | 2 | 3 | 3 | 2 | 3 | The cell fills the stage but its organelles are small, flat icons with equal weight and no hero subject, set against a generic blurry-bubble backdrop, so the highlighted part (Golgi) is not visually dominant. |
| heart | 57 | 3 | 4 | 4 | 3 | 4 | 3 | 2 | The scene is cluttered and confusing: the flow arrows cross over the heart and pass through the aorta, the labels are small, and the background is a generic bokeh backdrop rather than an inside-the-body setting, so the heart doesn't read as the clear hero of a step-by-step flow. |
| water-molecule | 61 | 3 | 4 | 4 | 3 | 4 | 3 | 3 | The molecule occupies only the middle of the stage with lots of empty brick wall around it, and the small labels, the 'Uneven charge' tag colliding with the faint negative marker, and the tiny charge icons feel cramped and undersized for a phone held sideways. |
| methane-combustion | 39 | 2 | 2 | 3 | 3 | 3 | 2 | 3 | Three small ball-and-stick molecules float in a mostly empty stage with a generic brick-wall backdrop, so nothing dominates and the scene reads as a plain diagram rather than an illustrated lab scene. |
| ww2-timeline | 36 | 2 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a small world-map badge with a thin timeline on a generic grid backdrop, so the WWII-in-Europe subject is neither illustrated nor large, and the text (labels, tick years) is small. |
| silk-road | 50 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | The map is faint, abstract landmass shapes with small route labels and thin arrows, and the camel hero sits apart from the route so the scene reads as a loose diagram rather than a full illustrated map of the Silk Road. |
| quadratic | 43 | 3 | 3 | 2 | 3 | 3 | 2 | 3 | The scene is a plain thin-line graph on a generic gradient backdrop with small dots and small labels, lacking a hero illustration or atmospheric depth, and the x1 label sits cramped against the curve and axis. |
| pythagoras | 32 | 2 | 2 | 2 | 3 | 3 | 2 | 2 | The scene is a plain thin-outline diagram on a generic gradient backdrop, with squares that are misdrawn and overlap (the leg square on the vertical side sits on the wrong side and the shapes crowd the origin), so it reads as a flat chart rather than a rich illustration. |
| bubble-sort | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | The scene is just six identical green bars on a generic starry or pastel backdrop with no hero object or topic-specific illustration, and the small value labels and tiny controls make it read as a plain chart rather than a crafted bubble-sort scene. |
| bfs | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The graph is a plain set of small boxes and thin arrows on a generic gradient backdrop, with no hero object or topic-specific illustration, and the bottom half of the stage is left empty. |
| supply-demand | 43 | 3 | 3 | 2 | 3 | 2 | 2 | 4 | It is a plain chart with thin lines and small axis text on a generic gradient backdrop (stars for night, sky for day) that has no connection to markets, so there is no illustrated hero subject beyond the small equilibrium dot. |
| korean-blocks | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a few small keycap-like tiles in two dashed boxes with a large empty lower half, a generic backdrop, and no real illustration of how letters merge into a syllable block. |
| sentence-tree | 32 | 2 | 2 | 2 | 3 | 2 | 1 | 4 | It is a plain tree diagram of small pill-shaped labels and thin lines on a generic gradient backdrop, with no hero illustration or topic-specific setting, leaving large empty areas and small text. |
| octave | 43 | 2 | 2 | 3 | 3 | 3 | 3 | 3 | Two small tuning forks sit far apart on a mostly empty stage with faint thin sound-wave rings, so there is no dominant hero and the wave/wavelength concept is barely shown, while the small labels and the leader line crossing the right fork's base look cramped. |
| water-cycle | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The scene has no single hero subject, and the thin vapour/rain arrows, the tiny river line with a stray yellow dot overlapping the sea edge and mountain base, and small labels make the water cycle hard to read. |
| git-branch | 39 | 2 | 2 | 2 | 3 | 3 | 2 | 4 | The scene is a plain node-and-arrow diagram of small circles on a generic gradient backdrop with no git-specific illustration or atmospheric setting, so nothing stands out as a hero and much of the stage is empty. |
| photosynthesis | 46 | 3 | 3 | 3 | 3 | 3 | 2 | 3 | The leaf is a plain flat green shape with no veins or plant context, and the generic hills-and-trees backdrop doesn't suggest the inside of a leaf, so the scene reads as a simple labelled diagram with small text and thin arrows. |
| eye-focus | 46 | 2 | 3 | 3 | 3 | 4 | 2 | 3 | The eye is small in the middle of a mostly empty stage with a generic tiled-wall backdrop, thin ray lines and small labels, and the lens label's pointer line crosses the cornea awkwardly. |
| lever | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The lever is a thin line with a tiny dot and small triangle on a generic starry/sky gradient with a mostly empty chart grid, so there is no hero illustration of a plank, load or effort and the scene feels like a plain diagram. |
| dns-lookup | 25 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | Small server icons and thin arrows sit in a sparse generic skyline scene with small labels, so nothing reads as a hero illustration of DNS, and the 'Name server' label overlaps the server icon while the browser label crowds the resolver. |
| epidemic | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | It is a standard line chart with thin curves and small axis and label text on a generic gradient backdrop, with no illustration of people or an epidemic, so fit and depth are the weakest. |
| moon-phases | 39 | 2 | 3 | 3 | 3 | 2 | 3 | 2 | The scene is a sparse diagram of small objects with large empty areas, the Moon is tiny and shown unlit and without its phase (in the day render it nearly vanishes), and the Earth looks like a ringed planet, so the lit-half teaching point isn't visible. |
| binary-search | 39 | 2 | 3 | 3 | 2 | 3 | 2 | 3 | The small bookshelf and tiny number bubbles sit in a mostly empty stage with a generic starry or sky backdrop, so the scene feels like a small diagram rather than a full illustration, and the bubble numbers are small and the 'Middle' label is modest. |
| french-revolution | 43 | 3 | 3 | 3 | 3 | 3 | 2 | 2 | The scene is a scatter of loosely related icons (castle, scroll, flag, star, figure) with overlapping labels and a generic city skyline that doesn't suit 1789 Paris, and the tiny timeline text and crowded Robespierre/Bastille labels around the castle feel cramped and unpolished. |
| spanish-verbs | 32 | 2 | 2 | 3 | 3 | 1 | 2 | 3 | The scene is a generic node-and-arrow diagram with small circles in a mostly empty stage, with nothing illustrating speaking or the verb hablar, and a starry/sky backdrop unrelated to Spanish conjugation. |
| doppler | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The ambulance is just a small yellow dot among thin concentric ovals on a plain graph, with no recognisable vehicle, road or listener figure, so the scene reads as a generic diagram rather than an illustration of the Doppler effect. |
| magellan | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | The world map is a small capsule in the left half of the stage with tiny continents and a cramped 'Atlantic'/'Ship' label pair, no visible route or ship hero, so the voyage itself has no clear focal subject. |

## Failures

- **circuit**, attempt 1:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **circuit**, attempt 2:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **heart**, attempt 1:
  - Step 1: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **ww2-timeline**, attempt 1:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "France" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Barbarossa" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Stalingrad" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "D-Day" has no free spot on the timeline. Use fewer events or shorter labels.
- **ww2-timeline**, attempt 2:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "France" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 3: The event label "Barbarossa" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "Stalingrad" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 5: The label "Invasion" of the link from "w.britain" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **supply-demand**, attempt 1:
  - Step 1: The label "P*" of line "pg" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **korean-blocks**, attempt 1:
  - Step 3: Text "Block 1" and text "한" overlap by 33 x 7 units. Move one of them.
  - Step 4: Text "Block 2" and text "글" overlap by 33 x 7 units. Move one of them.
- **sentence-tree**, attempt 1:
  - Step 1: Text "The" and text "determiner" overlap by 26 x 3 units. Move one of them.
  - Step 1: Text "cat" and text "noun" overlap by 23 x 3 units. Move one of them.
  - Step 1: Text "chased" and text "verb" overlap by 33 x 3 units. Move one of them.
  - Step 1: Text "the" and text "determiner" overlap by 23 x 3 units. Move one of them.
  - Step 1: Text "mouse" and text "noun" overlap by 36 x 3 units. Move one of them.
- **photosynthesis**, attempt 1:
  - Step 1: The label "water" of the link from "drop" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "water" of the link from "drop" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "water" of the link from "drop" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "water" of the link from "drop" to "leaf" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **dns-lookup**, attempt 1:
  - Step 1: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Site name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **dns-lookup**, attempt 2:
  - Step 1: The label "Name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Name server" of prop "ns" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **epidemic**, attempt 1:
  - Step 1: The label "Day 0" of dot "now" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **french-revolution**, attempt 1:
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: Things "bastille" and "terror" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Terror" has no free spot on the timeline. Use fewer events or shorter labels.
- **french-revolution**, attempt 2:
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: Things "bastille" and "rights" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The label "Robespierre" of prop "terror" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **doppler**, attempt 1:
  - Step 2: The label "Listener" of dot "ear" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Ambulance" of dot "amb" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 1:
  - Step 1: The label "Atlantic" of the link from "w.west-europe" to "w.brazil" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Strait" of the link from "w.brazil" to "w.andes" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Pacific" of the link from "w.andes" to "w.southeast-asia" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Indian Ocean" of the link from "w.southeast-asia" to "w.southern-africa" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Home" of the link from "w.southern-africa" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 2:
  - Step 1: The label "Atlantic" of the link from "w.west-europe" to "w.brazil" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Strait" of the link from "w.brazil" to "w.andes" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Pacific" of the link from "w.andes" to "w.southeast-asia" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Pacific" of the link from "w.andes" to "w.southeast-asia" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Home" of the link from "w.southern-africa" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
