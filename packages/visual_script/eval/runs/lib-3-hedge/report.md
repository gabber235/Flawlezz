# Visual eval: lib-3-hedge

- **Guide**: `guide.md`; **model**: claude-haiku-5-5 (`claude -p --model haiku --effort low`, thinking budget 0); 2 first answers asked for at once, times are wall time
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 16 of 20
- **Passing after one repair**: 20 of 20
- **Time to first frame**, search included (passing): median 23.0 s, worst 36.7 s; all requests: median 23.0 s, worst 36.7 s
- **Model call** (with its search turns): median 17.0 s, worst 28.0 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 9 of 20, used in 5 of those; 400 ms median, 2393 ms worst
- **Search**: 1 of 20 searched, 1 searches; search tool time per request 0.09 ms at most
- **Library used** in the final visual: 5 of 20 (look median 43); fallback to basic parts: 15 (look median 39)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 43, lowest 29, highest 61

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 5 of 11
- **Passing after one repair**: 8 of 11
- **Time to first frame**, search included (passing): median 26.6 s, worst 38.5 s; all requests: median 31.0 s, worst 54.7 s
- **Model call** (with its search turns): median 17.1 s, worst 38.0 s
- **Lookup** before the model (EmbeddingGemma): entries offered for 4 of 11, used in 3 of those; 213 ms median, 397 ms worst
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 3 of 11 (look median 36); fallback to basic parts: 8 (look median 39)
- **Lines written** (final attempt): median 50
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 29, highest 43

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no |  (44 ms) |  | pass | - | 43 | 19.7 | 883 | 138 | 252 | 344 | 23.0 | 50 |
| circuit | seen | no |  (50 ms) |  | fail | pass | 50 | 15.4 + 17.0 + 9.4 | 155 + 91 + 73 | 371 + 13 + 11 | 171 + 185 + 143 | 122 + 18 + 39 | 27.1 | 50 / 49 / 48 |
| tcp-handshake | seen | no |  (42 ms) |  | pass | - | 39 | 11.0 | 88 | 6 | 153 | 24 | 11.3 | 44 |
| animal-cell | seen | no | neuron 0.38 (73 ms) | "endoplasmic reticulum cell" (neuron, salt-crystal-lattice) | pass | - | 36 | 11.0 | 66 | 10 | 290 | 26 | 11.5 | 28 |
| heart | seen | yes | human-heart 0.54 (56 ms) |  | pass | - | 54 | 17.1 + 23.8 | 147 + 64 | 53 + 10 | 0 + 460 | 0 + 18 | 24.4 | 61 / 60 |
| water-molecule | seen | yes | water-molecule 0.73 (553 ms) |  | pass | - | 61 | 9.5 | 98 | 5 | 155 | 16 | 10.3 | 38 |
| methane-combustion | seen | no | reaction-equation 0.48, water-molecule 0.37 (89 ms) |  | pass | - | 36 | 28.0 | 928 | 271 | 428 | 283 | 30.1 | 62 |
| ww2-timeline | seen | no |  (722 ms) |  | pass | - | 36 | 13.2 | 100 | 46 | 268 | 26 | 14.4 | 49 |
| silk-road | seen | yes | laden-camel 0.47, world-map-continents 0.34 (519 ms) |  | fail | pass | 36 | 20.5 + 27.5 + 7.9 | 64 + 60 + 89 | 12 + 370 + 5 | 0 + 0 + 187 | 0 + 0 + 16 | 36.7 | 42 / 46 / 44 |
| quadratic | seen | no |  (556 ms) |  | pass | - | 36 | 23.2 | 1290 | 140 | 409 | 144 | 25.8 | 53 |
| pythagoras | seen | no |  (2393 ms) |  | fail | pass | 39 | 19.8 + 20.0 + 9.5 | 68 + 44 + 52 | 13 + 9 + 11 | 161 + 138 + 125 | 31 + 27 + 26 | 32.4 | 62 / 51 / 51 |
| two-dice | seen | no |  (548 ms) |  | pass | - | 57 | 11.6 | 79 | 7 | 172 | 15 | 12.4 | 48 |
| bubble-sort | seen | no | sorted-bookshelf 0.34 (500 ms) |  | pass | - | 43 | 22.7 | 55 | 300 | 311 | 20 | 23.9 | 79 |
| bfs | seen | no | maze-grid 0.43 (448 ms) |  | pass | - | 43 | 22.8 + 24.4 | 65 + 131 | 17 + 447 | 193 + 234 | 12 + 14 | 25.7 | 66 / 87 |
| supply-demand | seen | no |  (400 ms) |  | pass | - | 39 | 18.2 | 63 | 15 | 92 | 13 | 18.7 | 53 |
| korean-blocks | seen | yes | hanzi-character-scroll 0.35, letter-tile-rack 0.33 (458 ms) |  | pass | - | 29 | 17.0 | 48 | 18 | 129 | 12 | 17.7 | 44 |
| sentence-tree | seen | no |  (373 ms) |  | pass | - | 43 | 17.3 | 55 | 5 | 132 | 9 | 17.8 | 42 |
| octave | seen | yes | tuning-fork 0.42, acoustic-guitar 0.37 (332 ms) |  | fail | pass | 43 | 15.6 + 20.6 + 10.3 | 41 + 38 + 44 | 4 + 7 + 3 | 0 + 0 + 104 | 0 + 0 + 14 | 31.5 | 32 / 48 / 48 |
| water-cycle | seen | no |  (352 ms) |  | pass | - | 46 | 11.9 + 14.6 | 48 + 41 | 7 + 5 | 0 + 92 | 0 + 11 | 15.1 | 44 / 48 |
| git-branch | seen | no |  (286 ms) |  | pass | - | 32 | 11.7 + 12.7 | 47 + 34 | 4 + 2 | 0 + 99 | 0 + 9 | 13.1 | 42 / 44 |
| photosynthesis | held-out | no | reaction-equation 0.36 (397 ms) |  | fail | pass | 43 | 14.3 + 15.5 + 10.3 | 57 + 173 + 43 | 4 + 18 + 2 | 0 + 0 + 75 | 0 + 0 + 13 | 26.6 | 43 / 48 / 48 |
| eye-focus | held-out | yes | human-eye 0.62 (305 ms) |  | pass | - | 39 | 18.4 | 34 | 3 | 69 | 11 | 18.9 | 32 |
| lever | held-out | yes | balance-scale 0.45, piano-key-action 0.41, pendulum-clock-movement 0.38 (232 ms) |  | pass | - | 36 | 27.8 + 30.6 | 41 + 26 | 6 + 4 | 0 + 110 | 0 + 11 | 31.0 | 53 / 55 |
| dns-lookup | held-out | no |  (181 ms) |  | pass | - | 39 | 17.1 + 20.8 | 52 + 33 | 13 + 7 | 0 + 197 | 0 + 14 | 21.2 | 58 / 70 |
| epidemic | held-out | no |  (217 ms) |  | fail | fail | 29 | 18.0 + 19.2 + 12.0 | 63 + 61 + 56 | 95 + 1338 + 28 | 0 + 0 + 0 | 0 + 0 + 0 | 32.9 | 72 / 77 / 73 |
| moon-phases | held-out | no |  (228 ms) |  | fail | pass | 32 | 12.5 + 25.9 + 12.2 | 45 + 42 + 47 | 8 + 5 + 6 | 0 + 0 + 132 | 0 + 0 + 14 | 38.5 | 35 / 46 / 46 |
| binary-search | held-out | no |  (167 ms) |  | pass | - | 43 | 16.3 | 39 | 319 | 122 | 10 | 17.0 | 49 |
| french-revolution | held-out | no |  (201 ms) |  | fail | fail | 39 | 16.8 + 22.5 + 8.4 | 33 + 37 + 36 | 8 + 6 + 3 | 0 + 0 + 0 | 0 + 0 + 0 | 31.2 | 47 / 43 / 39 |
| spanish-verbs | held-out | no |  (144 ms) |  | pass | - | 39 | 14.7 | 46 | 6 | 194 | 10 | 15.2 | 53 |
| doppler | held-out | yes | tuning-fork 0.39 (143 ms) |  | fail | pass | 36 | 19.5 + 22.5 + 8.9 | 41 + 27 + 39 | 3 + 3 + 2 | 0 + 0 + 76 | 0 + 0 + 13 | 31.7 | 50 / 50 / 50 |
| magellan | held-out | no |  (213 ms) |  | fail | fail | 36 | 27.5 + 38.0 + 16.3 | 44 + 45 + 40 | 6 + 7 + 6 | 0 + 0 + 0 | 0 + 0 + 0 | 54.7 | 49 / 68 / 68 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 43 | 3 | 2 | 3 | 3 | 2 | 3 | 3 | The ball is a tiny dot and the dashed arc on a plain chart has no cannon, launcher or other hero object, so the scene reads as a generic graph rather than an illustrated projectile scene. |
| circuit | 50 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | The circuit is a sparse diagram of thin lines and small dots with a generic brick backdrop, and the battery, switch and resistor are small, simple shapes, so only the glowing bulb draws the eye. |
| tcp-handshake | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The laptop and server are small icons joined by a single thin arrow in a mostly empty middle, with a generic city skyline that has no link to networking and a handshake shown as a plain line rather than a vivid illustration of SYN, SYN-ACK and ACK packets. |
| animal-cell | 36 | 3 | 2 | 2 | 3 | 3 | 2 | 2 | The organelles are small, flat and scattered with the endoplasmic reticulum shown only as a text pill (no actual drawing), the Golgi is tiny, and the generic cell backdrop gives no clear hero subject or atmospheric setting. |
| heart | 54 | 3 | 4 | 3 | 3 | 4 | 3 | 2 | The heart is small relative to the stage with lots of empty space, the labels and arrows are thin and small, and the flow arrows overlap and cross awkwardly (the veins arrow passes through the lungs arrow and the 'Aorta' label collides with the Lungs label), while the dark/pale background is a generic backdrop rather than an inside-the-body setting. |
| water-molecule | 61 | 3 | 4 | 4 | 4 | 4 | 2 | 3 | The molecule is fairly small on a mostly empty stage with a generic tiled-wall backdrop, and the tiny partial-charge icons sit awkwardly far from the atoms with a long leader line, so the setting and layout feel weak for a water molecule topic. |
| methane-combustion | 36 | 2 | 2 | 2 | 3 | 3 | 2 | 3 | The three small molecules float sparsely on a generic faint brick-tile backdrop with flat thin-lined atoms and no glow, flame or heat cue, so the scene feels like a plain diagram rather than a rich illustration of combustion. |
| ww2-timeline | 36 | 2 | 2 | 2 | 3 | 2 | 2 | 4 | The scene is a thin timeline of small dots and a bar on a faint generic map backdrop, with no hero illustration of the war itself and the events marked only by small text labels. |
| silk-road | 36 | 2 | 3 | 2 | 3 | 2 | 2 | 3 | The map is a generic backdrop of faint landmasses with small pill labels and dashed arrows, the tiny camel is the only illustration, and the route nodes are not placed on recognisable geography, leaving much of the stage empty. |
| quadratic | 36 | 3 | 3 | 2 | 3 | 2 | 2 | 2 | The curve is clipped flat at the top, which looks like a rendering glitch, and the scene is a plain graph with small dots, thin lines and a generic gradient backdrop that has no connection to the topic. |
| pythagoras | 39 | 3 | 3 | 2 | 3 | 3 | 2 | 2 | The scene is a flat diagram with thin outlines on a generic backdrop, and the c² square is drawn wrongly (it does not sit on the hypotenuse as a true square) while the b² square crowds the labels and the A handle ring overlaps the 'drag' hint, so it reads as crude rather than a real illustration. |
| two-dice | 57 | 4 | 4 | 3 | 4 | 2 | 2 | 4 | It is a plain bar chart on a generic gradient backdrop with no dice or other illustration of the topic, so the subject is not conveyed by the picture itself. |
| bubble-sort | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | The scene is a generic bar chart of six equal-weight bars with a plain space or sky backdrop, so there is no hero object or illustration tied to bubble sorting and the numbers and labels are small. |
| bfs | 43 | 3 | 2 | 3 | 3 | 2 | 2 | 4 | The scene is a generic small-node tree diagram on a plain starry or sky backdrop with no clear hero object or topic-specific illustration, and the nodes occupy only part of the stage with sparse empty space at the bottom and right. |
| supply-demand | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | It is a generic chart with thin lines and a plain starry or sky gradient backdrop that has no link to markets, so the scene lacks a hero illustration and real depth, and the small axis labels and tick numbers are hard to read on a phone. |
| korean-blocks | 29 | 2 | 2 | 3 | 2 | 2 | 2 | 2 | The six identical blank jamo blocks with tiny dots, hairline connector labels and minuscule Korean letters never actually show 한 or 글 as visible syllable blocks, so the scene reads as a generic diagram on a plain backdrop instead of an illustration of letters combining. |
| sentence-tree | 43 | 3 | 2 | 2 | 3 | 3 | 2 | 4 | It is a plain tree of small nodes and boxes on a generic gradient backdrop with no hero object, and the day theme is washed out and unrelated to the topic. |
| octave | 43 | 2 | 3 | 3 | 3 | 3 | 2 | 3 | The two small tuning forks sit in a mostly empty stage with a generic starry or gradient backdrop, and the wave rings are faint and tiny, so the waves and wavelength difference the topic teaches are barely visible, while the labels and panel text are small. |
| water-cycle | 46 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | The scene has no single hero subject: the sea is a flat outlined blob with scattered dots, the mountains and cloud are small, generic shapes, and the labels are small, so the water cycle reads as a sparse diagram rather than an illustration. |
| git-branch | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a plain node-and-arrow diagram of small circles on a generic gradient backdrop, with the merge node only slightly emphasized and large empty areas, so it lacks any illustrated, topic-specific setting. |
| photosynthesis | 43 | 2 | 3 | 3 | 3 | 3 | 2 | 3 | The leaf is a plain flat green shape with small floating icons (tiny O2, CO2 pill, water drop) scattered across a generic hills backdrop, so the scene reads as a sparse diagram rather than a full illustration of a leaf doing photosynthesis, and the oxygen molecule floats unconnected at the top. |
| eye-focus | 39 | 2 | 3 | 3 | 3 | 3 | 2 | 2 | The eye is small and sits low-center on a mostly empty stage, with the object star far away in the corner and disconnected from the rays, which start abruptly as parallel lines at the cornea and look more like a plain diagram than an illustrated scene. |
| lever | 36 | 2 | 3 | 3 | 3 | 2 | 2 | 2 | The illustration is a balance scale rather than a plank-on-fulcrum lever, so it doesn't show the fulcrum moving or the heavy load being lifted, and it sits small in a generic brick-wall backdrop with the arrows and labels floating disconnected from the pans and the displayed 25 N/40 N values contradicting each other. |
| dns-lookup | 39 | 3 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a generic network diagram of small server icons and thin arrows with no clear hero object, and the city skyline backdrop has nothing to do with DNS. |
| epidemic | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The chart is a small, empty plot with a lone peak dot and cramped overlapping labels at the bottom-left, so the epidemic curves (which are not yet drawn) give no hero subject, and the generic city silhouettes and side stats panel add little topic-specific illustration. |
| moon-phases | 32 | 2 | 2 | 2 | 3 | 2 | 3 | 2 | The Earth, Sun and Moon are small, clustered at the left with no orbit shown, while the half-ellipse graph is an abstract, oddly stretched shape that does not read as a Moon phase, leaving the scene unbalanced and the topic poorly illustrated. |
| binary-search | 43 | 3 | 3 | 3 | 3 | 2 | 2 | 3 | The scene is a generic bar chart on a plain gradient backdrop with small labels and a side panel whose 'Range 8 to 10' conflicts with the highlighted 37 at position 10, so it reads as a data plot rather than an illustrated, topic-specific scene. |
| french-revolution | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The scene is a small generic scroll and a thin timeline floating on a mostly empty generic map-grid backdrop, with small labels and no real French Revolution imagery (Bastille, Paris, crowd), so it does not fill the stage or illustrate the topic. |
| spanish-verbs | 39 | 3 | 3 | 2 | 3 | 1 | 2 | 4 | The scene is a generic box-and-arrow diagram on a plain gradient backdrop with no illustration tied to speaking or Spanish verbs, so it reads as any-topic boxes and thin lines with modest-sized labels. |
| doppler | 36 | 2 | 3 | 3 | 3 | 2 | 2 | 2 | The hero is a small tuning fork on a wooden box labelled 'Siren' with no ambulance, no road and no visible listener-to-source relationship, so it reads as the wrong subject, while the stage is mostly empty and the 'Siren' label overlaps a cloud in the day render and floats away from the object. |
| magellan | 36 | 3 | 2 | 2 | 3 | 2 | 3 | 2 | The scene is a loose scatter of label pills, flags and crossing arrows over a faint map with no hero subject (no ship or clear globe route), and the arrows overlap the labels and each other, so the voyage is hard to read. |

## Failures

- **circuit**, attempt 1:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **circuit**, attempt 2:
  - Step 1: Text "Resistance" and text "6 Ω" overlap by 54 x 3 units. Move one of them.
- **heart**, attempt 1:
  - Step 2: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "aorta" of the link from "h.aortaTop" to "body" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 6: The label "arteries" of the link from "h.lungArteryRight" to "lungs" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **silk-road**, attempt 1:
  - Step 1: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "to Europe" of the link from "w.middle-east" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "to Europe" of the link from "w.middle-east" to "w.west-europe" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Silk Road" of the link from "w.china" to "w.middle-east" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **silk-road**, attempt 2:
  - Step 1: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 2: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 3: Things "w" and "samarkand" overlap. Move them further apart (their "at" values are too close).
  - Step 3: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 4: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
- **pythagoras**, attempt 1:
  - Step 2: Text "C" has a contrast of 4.2:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **pythagoras**, attempt 2:
  - Step 2: Text "C" has a contrast of 4.1:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
- **bfs**, attempt 1:
  - Step 1: Text "B" and text "queue" overlap by 10 x 3 units. Move one of them.
  - Step 1: Text "C" and text "queue" overlap by 10 x 3 units. Move one of them.
  - Step 1: Text "queue" has a contrast of 1.3:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "D" and text "queue" overlap by 11 x 3 units. Move one of them.
  - Step 3: Text "E" and text "queue" overlap by 9 x 3 units. Move one of them.
- **octave**, attempt 1:
  - Step 1: The label "440 Hz" of subject "hero" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "440 Hz" of subject "hero" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **octave**, attempt 2:
  - Step 1: The label "440 Hz" of subject "low" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "880 Hz" of subject "high" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "440 Hz" of subject "low" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "880 Hz" of subject "high" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "440 Hz" of subject "low" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **water-cycle**, attempt 1:
  - Step 3: Things "cloud" and "river" overlap. Move them further apart (their "at" values are too close).
  - Step 3: The label "rain" of the link from "cloud" to "mtn" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "runoff" of the link from "mtn" to "river" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "to sea" of the link from "river" to "sea" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **git-branch**, attempt 1:
  - Step 3: Things "m2" and "f1" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "m3" and "f2" overlap. Move them further apart (their "at" values are too close).
- **photosynthesis**, attempt 1:
  - Step 4: The label "O2" of the link from "leaf" to "oxy" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **photosynthesis**, attempt 2:
  - Step 2: Two things have the id "water"; every id in a scene must be unique.
  - Step 3: Two things have the id "co2"; every id in a scene must be unique.
  - Step 4: Two things have the id "sugar"; every id in a scene must be unique.
  - Step 4: The link from "leaf" to "sugar" runs through "co2". Move "co2" off the line between them, or bend the link.
- **lever**, attempt 1:
  - Step 1: The scene has 5 values; show at most 4.
  - Step 2: The scene has 5 values; show at most 4.
  - Step 3: The scene has 5 values; show at most 4.
  - Step 1 with load = 100: The scene has 5 values; show at most 4.
  - Step 2 with load = 100: The scene has 5 values; show at most 4.
- **dns-lookup**, attempt 1:
  - Step 1: The label "Site's name server" of prop "site" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Site's name server" of prop "site" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 3: The label "Site's name server" of prop "site" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 4: The label "Site's name server" of prop "site" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 5: The label "Site's name server" of prop "site" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **epidemic**, attempt 1:
  - Step 1: The label "Day 0" of dot "now" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **epidemic**, attempt 2:
  - Step 1: The label "Infected" of line "i" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The label "Recovered" of line "r" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "Recovered" of line "r" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **epidemic**, attempt 3:
  - Step 1: The scene has 5 values; show at most 4.
  - Step 1: The label "Recovered" of line "r" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The scene has 5 values; show at most 4.
  - Step 3: The scene has 5 values; show at most 4.
  - Step 4: The scene has 5 values; show at most 4.
- **moon-phases**, attempt 1:
  - Step 1: Value "Seen from Earth" "Dark: the lit side faces away from us" has 37 characters; keep it to 24 or shorten it.
  - Step 1: The link from "sun" to "earth" runs through "moon". Move "moon" off the line between them, or bend the link.
- **moon-phases**, attempt 2:
  - Step 1: Things "sun" and "moon" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "earth" and "moon" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The link from "sun" to "earth" runs through "moon". Move "moon" off the line between them, or bend the link.
  - Step 1: The label "sunlight" of the link from "sun" to "earth" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 2: The label "sunlight" of the link from "sun" to "earth" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **french-revolution**, attempt 1:
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The label "Terror" of span "terror" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
  - Step 1: The event label "Bastille" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Republic" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **french-revolution**, attempt 2:
  - Step 1: Event "e4" at 1799.90 is outside the timeline (1789 to 1799).
  - Step 1: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 1: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 2: Event "e4" at 1799.90 is outside the timeline (1789 to 1799).
  - Step 2: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
- **french-revolution**, attempt 3:
  - Step 2: The event label "Rights" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 4: The event label "Terror" has no free spot on the timeline. Use fewer events or shorter labels.
  - Step 5: The event label "Napoleon" has no free spot on the timeline. Use fewer events or shorter labels.
- **doppler**, attempt 1:
  - Step 2: Things "siren" and "car" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "car" and "listener" overlap. Move them further apart (their "at" values are too close).
- **doppler**, attempt 2:
  - Step 2: The label "sound" of the link from "siren" to "listener" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 1:
  - Step 1: The link from "sev" to "rio" runs through "fleet". Move "fleet" off the line between them, or bend the link.
  - Step 1: The link from "cape" to "sev" runs through "rio". Move "rio" off the line between them, or bend the link.
  - Step 1: The link from "cape" to "sev" runs through "fleet". Move "fleet" off the line between them, or bend the link.
  - Step 1: Things "sev" and "fleet" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "rio" and "str" overlap. Move them further apart (their "at" values are too close).
- **magellan**, attempt 2:
  - Step 1: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 1: The link from "strait" to "guam" runs through "brazil". Move "brazil" off the line between them, or bend the link.
  - Step 1: The link from "guam" to "cebu" runs through "tidore". Move "tidore" off the line between them, or bend the link.
  - Step 1: The link from "tidore" to "cape" runs through "strait". Move "strait" off the line between them, or bend the link.
  - Step 1: The label "Rio de Janeiro" of prop "brazil" has no free spot and covers other things or lines. Give the scene more room: fewer things, shorter labels or things further apart.
- **magellan**, attempt 3:
  - Step 1: Things "guam" and "tidore" overlap. Move them further apart (their "at" values are too close).
  - Step 1: The link from "strait" to "guam" runs through "brazil". Move "brazil" off the line between them, or bend the link.
  - Step 1: The link from "guam" to "cebu" runs through "tidore". Move "tidore" off the line between them, or bend the link.
  - Step 1: The link from "tidore" to "cape" runs through "cebu". Move "cebu" off the line between them, or bend the link.
  - Step 1: The link from "cape" to "spain" runs through "strait". Move "strait" off the line between them, or bend the link.
