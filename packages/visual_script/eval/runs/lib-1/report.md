# Visual eval: lib-1

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0)
- **Library**: 54 entries, searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 13 of 20
- **Passing after one repair**: 17 of 20
- **Time to first frame**, search included (passing): median 19.9 s, worst 40.8 s; all requests: median 20.0 s, worst 40.8 s
- **Model call** (with its search turns): median 15.6 s, worst 40.1 s
- **Search**: 20 of 20 searched, 20 searches; search tool time per request 0.13 ms at most
- **Library used** in the final visual: 2 of 20 (look median 57); fallback to basic parts: 18 (look median 43)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 43, lowest 25, highest 57

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 7 of 11
- **Passing after one repair**: 9 of 11
- **Time to first frame**, search included (passing): median 19.8 s, worst 35.6 s; all requests: median 21.2 s, worst 36.3 s
- **Model call** (with its search turns): median 16.5 s, worst 28.3 s
- **Search**: 11 of 11 searched, 11 searches; search tool time per request 0.10 ms at most
- **Library used** in the final visual: 2 of 11 (look median 50); fallback to basic parts: 9 (look median 39)
- **Lines written** (final attempt): median 42
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 29, highest 50

![Contact sheet](sheet-held-out.png)

Time to first frame adds the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no | "projectile launch cannon" () | fail | pass | 43 | 13.1 + 12.2 | 857 + 129 | 407 + 20 | 0 + 217 | 0 + 389 | 27.3 | 48 / 52 |
| circuit | seen | no | "electric circuit battery" (telephone-switchboard) | pass | - | 50 | 15.6 | 105 | 27 | 107 | 41 | 15.9 | 42 |
| tcp-handshake | seen | no | "laptop server network" (mycorrhizal-soil-slab, water-tower) | pass | - | 39 | 13.0 | 77 | 29 | 150 | 15 | 13.3 | 42 |
| animal-cell | seen | no | "animal cell" (laden-camel, neuron) | fail | fail | 36 | 13.6 + 12.0 | 61 + 43 | 13 + 3 | 0 + 0 | 0 + 0 | 25.8 | 30 / 30 |
| heart | seen | yes | "heart blood flow" (human-heart, hourglass) | fail | pass | 57 | 20.2 + 9.9 | 71 + 62 | 15 + 7 | 0 + 277 | 0 + 40 | 30.6 | 59 / 59 |
| water-molecule | seen | yes | "water molecule" (water-molecule, caffeine-molecule) | pass | - | 57 | 9.1 | 60 | 5 | 172 | 17 | 9.4 | 37 |
| methane-combustion | seen | no | "methane combustion molecules" (reaction-equation, salt-crystal-lattice) | pass | - | 36 | 40.1 | 179 | 317 | 144 | 13 | 40.8 | 52 |
| ww2-timeline | seen | no | "World War II timeline Europe" (world-map-continents, globe-on-stand) | fail | fail | 43 | 16.4 + 8.9 | 55 + 34 | 396 + 4 | 0 + 0 | 0 + 0 | 25.8 | 46 / 45 |
| silk-road | seen | no | "silk road route" (laden-camel, town-street-plan) | fail | pass | 43 | 17.9 + 10.8 | 55 + 44 | 7 + 5 | 0 + 152 | 0 + 31 | 28.9 | 44 / 48 |
| quadratic | seen | no | "parabola quadratic graph" (maze-grid) | pass | - | 46 | 19.7 | 69 | 11 | 123 | 17 | 20.0 | 63 |
| pythagoras | seen | no | "right triangle squares" (galton-board, town-street-plan) | pass | - | 25 | 19.7 | 54 | 6 | 89 | 31 | 19.9 | 43 |
| two-dice | seen | no | "two dice sum" (balance-scale, sorted-bookshelf) | pass | - | 50 | 15.6 | 76 | 8 | 395 | 21 | 16.1 | 54 |
| bubble-sort | seen | no | "bubble sort bars" (pictogram-bars, fan-of-playing-cards) | pass | - | 43 | 22.8 | 70 | 6 | 287 | 19 | 23.2 | 51 |
| bfs | seen | no | "graph nodes network" (neuron, maze-grid) | pass | - | 36 | 18.5 | 94 | 25 | 209 | 21 | 18.8 | 56 |
| supply-demand | seen | no | "supply demand curves" (water-tower) | pass | - | 25 | 19.8 | 72 | 12 | 106 | 14 | 20.0 | 52 |
| korean-blocks | seen | no | "hangul syllable blocks" (enzyme-and-substrate, town-street-plan) | fail | fail | 43 | 18.2 + 10.5 | 55 + 51 | 6 + 2 | 0 + 75 | 0 + 10 | 28.9 | 39 / 40 |
| sentence-tree | seen | no | "sentence tree diagram" (dictionary-entry-open, cutaway-callouts) | fail | pass | 46 | 17.7 + 8.8 | 58 + 45 | 9 + 4 | 101 + 98 | 10 + 7 | 26.8 | 56 / 56 |
| octave | seen | no | "sound wave frequency" (tuning-fork, gramophone) | pass | - | 43 | 17.7 | 44 | 364 | 117 | 17 | 18.2 | 42 |
| water-cycle | seen | no | "water cycle" (rain-gauge, water-tower) | pass | - | 46 | 12.6 | 40 | 8 | 83 | 10 | 12.7 | 37 |
| git-branch | seen | no | "git branch merge" (river-delta, neuron) | pass | - | 46 | 11.0 | 47 | 5 | 76 | 12 | 11.2 | 38 |
| photosynthesis | held-out | no | "leaf photosynthesis" (reaction-equation, mycorrhizal-soil-slab) | pass | - | 32 | 19.6 | 43 | 10 | 76 | 12 | 19.8 | 37 |
| eye-focus | held-out | yes | "human eye lens" (human-eye, human-heart) | pass | - | 50 | 16.5 | 40 | 5 | 34 | 18 | 16.6 | 29 |
| lever | held-out | no | "lever fulcrum plank" (piano-key-action, balance-scale) | pass | - | 29 | 21.1 | 40 | 6 | 57 | 25 | 21.2 | 46 |
| dns-lookup | held-out | no | "DNS lookup servers" () | fail | pass | 36 | 15.5 + 7.1 | 46 + 48 | 5 + 3 | 0 + 134 | 0 + 20 | 22.9 | 47 / 47 |
| epidemic | held-out | no | "epidemic spread curve" (galton-board, tuning-fork) | pass | - | 36 | 12.2 | 56 | 23 | 122 | 20 | 12.4 | 57 |
| moon-phases | held-out | no | "moon phases orbit" () | fail | fail | 39 | 17.8 + 16.1 | 37 + 35 | 4 + 1 | 0 + 0 | 0 + 0 | 34.0 | 33 / 33 |
| binary-search | held-out | no | "binary search array" (sorted-bookshelf, maze-grid) | pass | - | 39 | 11.8 | 45 | 7 | 89 | 10 | 11.9 | 42 |
| french-revolution | held-out | no | "Bastille fortress storming" () | fail | fail | 39 | 18.7 + 17.5 | 49 + 38 | 5 + 4 | 0 + 0 | 0 + 0 | 36.3 | 44 / 42 |
| spanish-verbs | held-out | no | "Spanish verb conjugation" () | pass | - | 43 | 16.0 | 47 | 6 | 88 | 9 | 16.2 | 36 |
| doppler | held-out | no | "ambulance siren sound" (gramophone, loudspeaker-cutaway) | pass | - | 39 | 28.3 | 50 | 34 | 106 | 14 | 28.5 | 52 |
| magellan | held-out | yes | "sailing ship globe" (globe-on-stand, world-map-continents) | fail | pass | 46 | 28.3 + 7.0 | 71 + 63 | 5 + 3 | 0 + 192 | 0 + 14 | 35.6 | 48 / 46 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 43 | 3 | 2 | 2 | 4 | 2 | 3 | 3 | The ball is a tiny dot at the end of a thin arc on a generic chart, with no launcher or cannon, so the scene reads as a plain graph rather than an illustrated projectile scene. |
| circuit | 50 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | The circuit is a sparse set of thin lines with a small battery and bulb and a tiny switch, on a generic brick-wall lab backdrop, so the bulb lacks a hero glow and the label text is small. |
| tcp-handshake | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The laptop, server and single thin TCP line are small icons in a mostly empty stage with a generic city skyline that has no link to a network handshake, and the final frame shows no SYN/SYN-ACK/ACK packets or labels, so the topic is only conveyed by tiny text. |
| animal-cell | 36 | 3 | 3 | 2 | 3 | 2 | 2 | 2 | The big white 'Endoplasmic reticulum' circle is a flat, blank disc that covers the cell interior and overlaps the nucleus and membrane, so it reads as a clumsy placeholder instead of an illustrated organelle, and the generic cell outline and backdrop give little sense of the topic or of depth. |
| heart | 57 | 3 | 4 | 4 | 3 | 4 | 2 | 3 | The heart occupies only the center with small thin-line arrows, a tiny body figure and small lungs scattered around it, and the background is a generic blurred-bokeh backdrop rather than an inside-the-body setting, with small labels and a cramped, hard-to-follow flow path. |
| water-molecule | 57 | 3 | 4 | 4 | 3 | 4 | 2 | 3 | The lab-wall tile backdrop is generic and the molecule leaves large empty areas, while the tiny partial-charge label and small charge markers (one hidden behind the label) feel cramped and unclear. |
| methane-combustion | 36 | 2 | 2 | 2 | 3 | 3 | 2 | 3 | The small molecules sit scattered in a mostly empty stage with a generic brick-wall backdrop, no clear hero, and the molecules look like flat small marks with awkwardly placed labels and an uneven layout. |
| ww2-timeline | 43 | 2 | 3 | 3 | 3 | 2 | 3 | 3 | The scene is a small globe and a thin timeline floating on a generic map backdrop, with small labels, so it feels sparse and does not illustrate the war's turning points or Europe itself. |
| silk-road | 43 | 2 | 2 | 2 | 3 | 3 | 3 | 4 | The five identical small castle icons are spread thinly across a mostly empty map with only faint landmass shapes and tiny dashed arrows, so there is no hero subject, no real terrain or caravan, and the route reads as a generic diagram. |
| quadratic | 46 | 3 | 3 | 2 | 3 | 3 | 2 | 4 | The scene is a plain graph with thin lines and small dots on a generic gradient backdrop, so it lacks a hero illustration, rich depth, and a topic-specific setting, and the axis tick labels and Root/Vertex labels are small for a phone held sideways. |
| pythagoras | 25 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | The scene is a plain coordinate-grid diagram with thin outlines, small dots and tiny labels on a generic backdrop, and the squares overlap the axes and the 'Right triangle' label, so nothing reads as an illustrated hero object. |
| two-dice | 50 | 3 | 4 | 3 | 3 | 2 | 2 | 4 | It is a plain bar chart on a generic gradient backdrop with no dice or other illustration of the topic, and the small count labels and axis numbers are hard to read on a phone. |
| bubble-sort | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | It is a generic bar chart of six equal-weight bars with small labels and a generic starry or sky backdrop, so there is no hero object or topic-specific illustration of bubbling or swapping. |
| bfs | 36 | 2 | 2 | 2 | 3 | 2 | 2 | 4 | It is a generic tree diagram of small tiles and thin lines on a plain gradient backdrop, with no hero subject, little use of the stage, and nothing that ties it to breadth first search beyond the small queue panel. |
| supply-demand | 25 | 2 | 2 | 1 | 3 | 2 | 1 | 3 | It is a plain line chart with thin curves and a small equilibrium dot on a generic gradient backdrop, with no illustrated subject or topical setting, and the 'Old demand' and 'Demand' labels sit crowded together on the same line. |
| korean-blocks | 43 | 2 | 3 | 3 | 3 | 2 | 2 | 4 | The scene is a generic diagram of three small tiles with arrows into a small circle, leaving the right half of the stage mostly empty, with a generic starry/sky backdrop that has no connection to Korean writing and a hero block (한) that is too small to dominate. |
| sentence-tree | 46 | 3 | 2 | 3 | 4 | 3 | 2 | 3 | The tree is a generic diagram of equal-weight bubbles on a plain gradient backdrop with no clear hero element or topic-specific setting, and the word bubbles are oddly sized with the lower-right nodes cramped and the left side of the stage left empty. |
| octave | 43 | 3 | 3 | 2 | 3 | 3 | 2 | 3 | The scene is two plain line graphs on a generic starry/gradient backdrop with small axis labels and dense, overlapping yellow waveform, lacking any illustrated hero object or topic-specific setting like an instrument or sound source. |
| water-cycle | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | The scene is a flat diagram of small icons and thin arrows with no clear hero subject, and the tiny sea-outline blob and small mountain leave much of the stage empty while labels stay small. |
| git-branch | 46 | 3 | 3 | 3 | 3 | 3 | 2 | 3 | The scene is a generic diagram of small circles and thin lines on a plain gradient backdrop, with a small 'branch'/'merge' label text and no setting that suggests version control, so it lacks a hero subject and an atmospheric, topic-specific illustration. |
| photosynthesis | 32 | 2 | 2 | 3 | 3 | 2 | 2 | 2 | The scene is a thin horizontal row of small icons and blank '+' and arrow bubbles with no leaf, roots or plant as a hero, so it reads as a generic diagram, and the labels sit awkwardly over the hills and trees (e.g. 'Sunlight' overlapping a tree). |
| eye-focus | 50 | 2 | 3 | 3 | 3 | 4 | 3 | 3 | The eye occupies only a small central portion of the stage with large empty areas around it, and the thin ray lines, small labels, and a lens callout line that crosses the cornea make the scene feel like a modest diagram rather than a full illustration. |
| lever | 29 | 3 | 2 | 1 | 3 | 2 | 2 | 2 | The lever is a thin line on a plain chart grid with a tiny fulcrum dot and no illustrated plank, load or fulcrum, so it reads as a generic diagram rather than a real lever scene (and the plank's tilt leaves the load and effort arrows floating off its ends). |
| dns-lookup | 36 | 2 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a generic diagram of identical server boxes and thin arrows with a city skyline unrelated to DNS, so there is no hero object, the stage is only moderately used, and the labels are small. |
| epidemic | 36 | 3 | 2 | 2 | 3 | 2 | 2 | 3 | It is a plain line chart with three similar thin curves over a generic city skyline that does not relate to the epidemic, so there is no hero subject, and the small axis and curve labels (with Infected/Susceptible labels sitting loosely near the curves) give it little illustrated character. |
| moon-phases | 39 | 2 | 2 | 3 | 3 | 3 | 3 | 2 | The Moon is a tiny dot crammed against the Earth at the left edge with its label nearly touching Earth's, leaving most of the stage empty and the Moon almost invisible (especially in the day render where it washes out), so the phase geometry isn't legible as an illustration of the topic. |
| binary-search | 39 | 3 | 2 | 3 | 3 | 2 | 2 | 3 | It is a generic bar chart with a barely highlighted middle bar on a plain gradient backdrop, so the binary-search idea of discarding halves is not shown and nothing is illustrated for the topic. |
| french-revolution | 39 | 3 | 2 | 3 | 3 | 3 | 2 | 2 | Labels (Terror, Bastille, Rights, Republic, Napoleon) collide and float unattached to their objects, the Terror badge overlaps the castle, and the generic grid/map backdrop plus small timeline leaves no single hero subject. |
| spanish-verbs | 43 | 3 | 3 | 2 | 3 | 2 | 2 | 4 | It is a generic hub-and-spoke diagram of small boxes and thin arrows on a plain backdrop with nothing that illustrates speaking or the verb, and the small ending labels sit on thin lines in a lot of empty space. |
| doppler | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | The ambulance is a tiny dot and the scene is mostly thin concentric rings on a generic hills backdrop, with no recognisable ambulance or listener illustration and small labels, so it reads as a plain diagram rather than a real illustration. |
| magellan | 46 | 3 | 2 | 3 | 4 | 2 | 3 | 3 | The scene is a generic world map with no visible route, ship, or Magellan-specific markers (the 'Ships 1' counter is the only hint), so it fails to illustrate the voyage and has no clear hero subject. |

## Failures

- **projectile**, attempt 1:
  - Step 2 with angle = 80: Dot "ball" at P(6.980002925013649, 19.792781844754163) is outside the chart (x 0 to 50, y 0 to 12). Widen the axes or keep the dot inside.
- **animal-cell**, attempt 1:
  - Step 1: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
- **animal-cell**, attempt 2:
  - Step 1: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
  - Step 4: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
- **heart**, attempt 1:
  - Step 1: The label "pulmonary artery" of the link from "h.lungArteryLeft" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "pulmonary veins" of the link from "lungs" to "h.lungVeins" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "pulmonary artery" of the link from "h.lungArteryLeft" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **ww2-timeline**, attempt 1:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "France" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "France" has no free spot on the timeline. Use fewer events or shorter labels.
- **ww2-timeline**, attempt 2:
  - Step 1: The event label "Poland" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "France" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "Stalingrad" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 5: The event label "D-Day" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 6: The event label "V-E Day" has no free spot on the timeline. Use fewer events or shorter labels.
- **silk-road**, attempt 1:
  - Step 2: Value "Goods" "Water and jade are traded" has 25 characters; keep it to 24 or shorten it.
  - Step 3: Value "Goods" "Silk is traded for silver" has 25 characters; keep it to 24 or shorten it.
  - Step 4: The label "Constantinople" of prop "con" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: Value "Goods" "Eastern goods reach Europe" has 26 characters; keep it to 24 or shorten it.
- **korean-blocks**, attempt 1:
  - Step 1: The link from "L00" to "B0" runs through "L01". Move "L01" off the line between them, or bend the link.
  - Step 1: The link from "L00" to "B0" runs through "L02". Move "L02" off the line between them, or bend the link.
  - Step 1: The link from "L01" to "B0" runs through "L02". Move "L02" off the line between them, or bend the link.
  - Step 2: The link from "L10" to "B1" runs through "L11". Move "L11" off the line between them, or bend the link.
  - Step 2: The link from "L10" to "B1" runs through "L12". Move "L12" off the line between them, or bend the link.
- **korean-blocks**, attempt 2:
  - Step 1: Text "Block" and text "한" overlap by 33 x 7 units. Move one of them.
  - Step 2: Text "Block" and text "글" overlap by 33 x 7 units. Move one of them.
  - Step 3: Text "Block" and text "한, 글" overlap by 40 x 7 units. Move one of them.
- **sentence-tree**, attempt 1:
  - Step 4: Text "The" and text "determiner" overlap by 26 x 3 units. Move one of them.
  - Step 4: Text "cat" and text "noun" overlap by 23 x 3 units. Move one of them.
  - Step 4: Text "chased" and text "verb" overlap by 33 x 3 units. Move one of them.
  - Step 4: Text "the" and text "determiner" overlap by 23 x 3 units. Move one of them.
  - Step 4: Text "mouse" and text "noun" overlap by 36 x 3 units. Move one of them.
- **dns-lookup**, attempt 1:
  - Step 1: The link from "resolver" to "site" runs through "com". Move "com" off the line between them, or bend the link.
  - Step 2: The link from "resolver" to "site" runs through "com". Move "com" off the line between them, or bend the link.
  - Step 3: The link from "resolver" to "site" runs through "com". Move "com" off the line between them, or bend the link.
  - Step 4: The link from "resolver" to "site" runs through "com". Move "com" off the line between them, or bend the link.
  - Step 5: The link from "resolver" to "site" runs through "com". Move "com" off the line between them, or bend the link.
- **moon-phases**, attempt 1:
  - Step 3: The link from "sun" to "moon" runs through "earth". Move "earth" off the line between them, or bend the link.
- **moon-phases**, attempt 2:
  - Step 3: The link from "sun" to "moon" runs through "earth". Move "earth" off the line between them, or bend the link.
  - Step 4: The link from "sun" to "moon" runs through "earth". Move "earth" off the line between them, or bend the link.
- **french-revolution**, attempt 1:
  - Step 1: Two things have the id "terror"; every id in a scene must be unique.
  - Step 1: Things "bastille" and "cannon" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The label "Rights of Man" of prop "rights" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Republic" of prop "republic" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Napoleon" of prop "napoleon" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **french-revolution**, attempt 2:
  - Step 1: Things "rights" and "terror" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The label "Rights" of prop "rights" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Napoleon" of prop "napoleon" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **magellan**, attempt 1:
  - Step 1: The label "Atlantic" of the link from "map.west-europe" to "map.brazil" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Strait" of the link from "map.brazil" to "map.andes" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Pacific" of the link from "map.andes" to "map.southeast-asia" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Indian Ocean" of the link from "map.southeast-asia" to "map.southern-africa" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Cape of Good Hope" of the link from "map.southern-africa" to "map.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
