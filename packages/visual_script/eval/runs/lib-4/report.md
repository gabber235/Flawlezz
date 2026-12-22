# Visual eval: lib-4

- **Guide**: `guide.md`; **model**: anthropic/claude-haiku-5.5 (OpenRouter, reasoning effort low)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 18 of 20
- **Passing after one repair**: 20 of 20
- **Time to first frame**, search included (passing): median 12.5 s, worst 22.6 s; all requests: median 12.5 s, worst 22.6 s
- **Model call** (with its search turns): median 10.9 s, worst 21.7 s
- **Model stages** (every answer): thinking median 8.7 s, worst 18.9 s; writing median 2.1 s, worst 3.8 s; output tokens median 2377, worst 5404, of which thinking median 1521, worst 4382
- **Lookup** before the model (EmbeddingGemma): entries offered for 8 of 20, used in 5 of those; 23 ms median, 44 ms worst
- **Search**: 0 of 20 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 5 of 20 (look median 43); fallback to basic parts: 15 (look median 39)
- **Lines written** (final attempt): median 48
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 29, highest 68

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 8 of 11
- **Passing after one repair**: 11 of 11
- **Time to first frame**, search included (passing): median 12.1 s, worst 21.3 s; all requests: median 12.1 s, worst 21.3 s
- **Model call** (with its search turns): median 11.0 s, worst 21.0 s
- **Model stages** (every answer): thinking median 9.3 s, worst 18.9 s; writing median 2.0 s, worst 3.5 s; output tokens median 2366, worst 4495, of which thinking median 1526, worst 3629
- **Lookup** before the model (EmbeddingGemma): entries offered for 3 of 11, used in 1 of those; 25 ms median, 34 ms worst
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 1 of 11 (look median 43); fallback to basic parts: 10 (look median 36)
- **Lines written** (final attempt): median 47
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 36, lowest 18, highest 50

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no |  (19 ms) |  | pass | - | 39 | 11.4 | 912 | 442 | 275 | 219 | 13.3 | 56 |
| circuit | seen | no |  (20 ms) |  | pass | - | 46 | 12.0 | 143 | 355 | 154 | 87 | 12.7 | 52 |
| tcp-handshake | seen | no |  (27 ms) |  | pass | - | 32 | 3.1 | 80 | 7 | 120 | 14 | 3.3 | 43 |
| animal-cell | seen | no | neuron 0.37 (22 ms) |  | pass | - | 29 | 6.5 | 113 | 9 | 247 | 18 | 6.9 | 37 |
| heart | seen | yes | human-heart 0.49 (24 ms) |  | pass | - | 61 | 9.1 | 92 | 12 | 186 | 22 | 9.4 | 62 |
| water-molecule | seen | yes | water-molecule 0.58, caffeine-molecule 0.34 (19 ms) |  | pass | - | 68 | 5.9 | 91 | 16 | 240 | 21 | 6.3 | 42 |
| methane-combustion | seen | no |  (18 ms) |  | pass | - | 39 | 21.7 | 145 | 447 | 178 | 42 | 22.6 | 69 |
| ww2-timeline | seen | no |  (37 ms) |  | pass | - | 36 | 3.0 | 48 | 11 | 191 | 12 | 3.3 | 39 |
| silk-road | seen | yes | laden-camel 0.43, world-map-continents 0.34 (23 ms) |  | fail | pass | 36 | 10.9 + 7.1 | 75 + 64 | 17 + 11 | 0 + 207 | 0 + 52 | 18.4 | 47 / 47 |
| quadratic | seen | no |  (27 ms) |  | pass | - | 36 | 16.7 | 68 | 14 | 160 | 16 | 17.0 | 57 |
| pythagoras | seen | no |  (14 ms) |  | pass | - | 39 | 11.6 | 50 | 5 | 83 | 13 | 11.8 | 46 |
| two-dice | seen | no |  (27 ms) |  | pass | - | 64 | 9.4 | 85 | 372 | 258 | 20 | 10.2 | 43 |
| bubble-sort | seen | no | sorted-bookshelf 0.32, fan-of-playing-cards 0.32 (44 ms) |  | pass | - | 46 | 21.3 | 54 | 5 | 286 | 11 | 21.7 | 81 |
| bfs | seen | no | maze-grid 0.41 (35 ms) |  | pass | - | 36 | 14.5 | 61 | 413 | 212 | 11 | 15.2 | 52 |
| supply-demand | seen | no |  (18 ms) |  | pass | - | 32 | 8.4 | 55 | 8 | 95 | 18 | 8.6 | 48 |
| korean-blocks | seen | yes | letter-tile-rack 0.36, hanzi-character-scroll 0.33 (24 ms) |  | fail | pass | 32 | 11.3 + 5.7 | 63 + 61 | 6 + 3 | 115 + 96 | 11 + 16 | 17.4 | 46 / 45 |
| sentence-tree | seen | no |  (35 ms) |  | pass | - | 39 | 11.9 | 69 | 318 | 115 | 14 | 12.5 | 55 |
| octave | seen | yes | tuning-fork 0.40, acoustic-guitar 0.32 (17 ms) |  | pass | - | 43 | 15.0 | 51 | 5 | 90 | 21 | 15.2 | 49 |
| water-cycle | seen | no |  (17 ms) |  | pass | - | 43 | 8.2 | 45 | 13 | 96 | 11 | 8.4 | 46 |
| git-branch | seen | no |  (18 ms) |  | pass | - | 39 | 8.2 | 62 | 5 | 115 | 11 | 8.4 | 47 |
| photosynthesis | held-out | no |  (25 ms) |  | pass | - | 50 | 4.2 | 57 | 7 | 94 | 10 | 4.4 | 47 |
| eye-focus | held-out | yes | human-eye 0.54 (22 ms) |  | pass | - | 43 | 11.0 | 34 | 6 | 75 | 23 | 11.2 | 41 |
| lever | held-out | no | balance-scale 0.47, piano-key-action 0.44, water-tower 0.41 (20 ms) |  | pass | - | 32 | 15.7 | 33 | 3 | 51 | 9 | 15.9 | 37 |
| dns-lookup | held-out | no |  (17 ms) |  | fail | pass | 39 | 11.4 + 4.9 | 51 + 37 | 7 + 10 | 0 + 194 | 0 + 9 | 16.6 | 62 / 63 |
| epidemic | held-out | no |  (28 ms) |  | pass | - | 36 | 12.0 | 89 | 1342 | 276 | 19 | 13.8 | 62 |
| moon-phases | held-out | no |  (33 ms) |  | pass | - | 36 | 8.6 | 33 | 8 | 146 | 8 | 8.8 | 38 |
| binary-search | held-out | no | sorted-bookshelf 0.32 (24 ms) |  | pass | - | 43 | 11.7 | 92 | 6 | 252 | 27 | 12.1 | 39 |
| french-revolution | held-out | no |  (27 ms) |  | pass | - | 39 | 9.3 | 40 | 22 | 159 | 9 | 9.6 | 49 |
| spanish-verbs | held-out | no |  (26 ms) |  | fail | pass | 18 | 3.7 + 7.9 | 55 + 43 | 0 + 4 | 0 + 119 | 0 + 7 | 11.9 | 51 / 44 |
| doppler | held-out | no |  (16 ms) |  | pass | - | 36 | 21.0 | 50 | 25 | 112 | 16 | 21.3 | 52 |
| magellan | held-out | no |  (34 ms) |  | fail | pass | 29 | 12.6 + 5.3 | 47 + 43 | 24 + 3 | 0 + 164 | 0 + 19 | 18.2 | 51 / 50 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 39 | 2 | 2 | 2 | 4 | 2 | 3 | 3 | The scene is a plain chart with a thin arc and a tiny ball in a mostly empty plot, with no launcher, no hero object and no sense of depth, so it reads as a generic graph rather than an illustrated projectile scene. |
| circuit | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The circuit is a sparse set of thin lines with a small bulb and tiny resistor and switch, and the wiring is awkward (the battery wire and switch leave stray gaps, the bulb connects oddly), so it reads as a generic diagram rather than a rich illustrated bench scene. |
| tcp-handshake | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a generic laptop, server and thin line with the bottom half of the stage empty and a plain starry/gradient backdrop, so nothing shows the handshake itself or ties the picture to networking beyond two small icons. |
| animal-cell | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The cell is a flat, pale oval with small, thinly drawn organelles (the Golgi is a few tiny yellow lines overlapping the membrane edge), and the 'Endoplasmic reticulum' is shown as a floating text pill instead of an actual folded-membrane drawing, so the highlighted part of this step has no real illustration and no clear hero. |
| heart | 61 | 3 | 4 | 4 | 3 | 4 | 3 | 3 | The heart sits small in the left-middle of the stage with large empty areas, tiny labels, and tangled vessels and arrows that cross the heart, while the background is only generic soft bokeh rather than an inside-the-body setting. |
| water-molecule | 68 | 3 | 4 | 4 | 4 | 4 | 3 | 4 | The molecule sits small in the middle-left with a lot of empty stage around it, and the generic tiled-wall backdrop, tiny partial-charge markers and the faint, thin connecting line to the label make the scene feel less like a full illustration of water. |
| methane-combustion | 39 | 2 | 2 | 2 | 4 | 3 | 2 | 3 | Small flat ball-and-stick molecules sit sparsely on a generic brick-wall backdrop with lots of empty space, no single hero subject, and little shading or glow, so it reads as a plain diagram rather than an illustrated scene. |
| ww2-timeline | 36 | 2 | 2 | 2 | 3 | 2 | 3 | 3 | The timeline is a thin line with small dots and a small info card on a mostly empty stage, so there is no hero illustration and little to show this is WWII in Europe beyond the faint map shapes in the background. |
| silk-road | 36 | 2 | 2 | 2 | 3 | 2 | 3 | 3 | The scene is mostly small pill labels and a dashed line scattered over a faint backdrop, with the route barely drawn, no caravan or terrain illustrated, and a tiny world-map inset as the only picture, so it reads as a generic diagram rather than a Silk Road map. |
| quadratic | 36 | 3 | 3 | 1 | 3 | 3 | 2 | 2 | The graph is a flat thin-line plot on a generic gradient backdrop with small dots and a curve that is clipped into flat horizontal segments at the top, so it lacks depth, a hero subject and a topic-specific setting. |
| pythagoras | 39 | 3 | 3 | 2 | 3 | 3 | 2 | 2 | The squares are drawn as axis-aligned rectangles floating apart from a missing triangle (the hypotenuse square is a tilted parallelogram that doesn't attach to any visible right triangle), with the 'Triangle' label overlapping the b² square and a² label clipping its edge, so the geometry reads as broken on a generic gridded backdrop. |
| two-dice | 64 | 4 | 5 | 3 | 4 | 3 | 2 | 4 | The setting is a generic starry-night/sky gradient with no dice or table to tie it to the topic, and the plain bar chart reads as a generic histogram rather than an illustration of rolling two dice. |
| bubble-sort | 46 | 3 | 2 | 3 | 3 | 3 | 2 | 4 | Six identical green bars on a generic gradient backdrop give no hero subject and no topic-specific setting, and the bars' value labels are small while the stage has large empty areas at the top-left and sides. |
| bfs | 36 | 2 | 2 | 3 | 3 | 2 | 2 | 3 | It is a generic node-and-line graph with small circles, a plain gradient backdrop and a small info panel, so nothing about the picture says breadth first search and the scene leaves much of the stage empty, with the queue shown only as a small text readout instead of a drawn queue. |
| supply-demand | 32 | 3 | 2 | 2 | 3 | 2 | 1 | 3 | It is a plain line chart with a tiny equilibrium dot and thin lines on a generic starry or sky gradient backdrop that has nothing to do with markets, so it lacks a hero illustration and a fitting setting. |
| korean-blocks | 32 | 2 | 3 | 3 | 2 | 2 | 2 | 2 | The scene is a row of small identical blocks with tiny dots and hairline leader lines to very small jamo labels, which are cramped and disconnected from the blocks, so the actual letter-to-syllable combining isn't shown and the generic night/sky backdrop says nothing about Korean writing. |
| sentence-tree | 39 | 3 | 2 | 2 | 3 | 2 | 2 | 4 | The tree is a generic diagram of small pill-shaped labels and thin arrows on a plain gradient backdrop, with no hero object, no illustrative depth, and a setting unrelated to grammar. |
| octave | 43 | 2 | 3 | 3 | 3 | 3 | 2 | 3 | Two small tuning forks sit far apart in a mostly empty stage with a generic starry/gradient backdrop, no visible sound waves beyond faint rings, and the slider panel text is small. |
| water-cycle | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The river is just a small droplet and a dot with no actual river drawn, the sea oval overlaps the mountain base awkwardly, and the scene lacks a clear hero subject, so the runoff step is hard to read. |
| git-branch | 39 | 3 | 2 | 2 | 3 | 3 | 2 | 3 | It is a plain node-and-arrow diagram with small commit pills and a generic starry or sky backdrop, with no hero object and little depth, plus a large empty area in the lower right and a stat card that adds little. |
| photosynthesis | 50 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | The leaf is a plain flat green shape with thin arrows and small dot markers, so the scene reads as a generic labeled diagram rather than a rich illustration, and the small labels (CO2, water, sugar, oxygen) are tiny for a sideways phone. |
| eye-focus | 43 | 2 | 3 | 3 | 3 | 4 | 2 | 2 | The eye is small and sits in the right-center of a mostly empty stage, with the lens, rays and retina crammed into a tiny area, overlapping marks and a lot of unused space, and the backdrop is just generic soft bokeh blobs rather than anything suggesting the inside of a body or an optics bench. |
| lever | 32 | 2 | 2 | 3 | 3 | 2 | 2 | 2 | The lever plank is a thin curved line that barely reads as a plank, with a tiny map-pin fulcrum and a generic hills backdrop, so the subject is weak and the load cube sits detached from the line's end. |
| dns-lookup | 39 | 3 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a generic diagram of identical server boxes and arrows with a stock city skyline that has nothing to do with DNS, so there is no hero object, and the small labels (some crossing the line to the site name server) feel cramped. |
| epidemic | 36 | 3 | 2 | 2 | 3 | 2 | 2 | 3 | It is a plain line chart of three curves with small axis text and a generic bokeh backdrop, with no illustration of people or an epidemic to make the topic recognisable or give a clear hero subject. |
| moon-phases | 36 | 2 | 2 | 3 | 3 | 2 | 3 | 2 | The Moon is a tiny dot beneath the Earth while a disconnected 'Left half lit' circle floats to the right, so the Sun–Earth–Moon geometry is confusing, the Moon nearly vanishes in the day render, and large parts of the stage are empty. |
| binary-search | 43 | 3 | 3 | 2 | 3 | 2 | 2 | 4 | The scene is a generic bar chart on a plain gradient backdrop with small labels and no illustrated subject or topic-specific setting, so it reads like any sorted-data chart rather than a hand-made concept for binary search. |
| french-revolution | 39 | 3 | 2 | 3 | 2 | 3 | 2 | 3 | The scene is a scatter of equally weighted small icons (Bastille, scroll, flag, two figures) with no single hero, over a generic city skyline that does not suggest Revolutionary Paris, and the timeline labels are tiny and crowded around 1789-1790. |
| spanish-verbs | 18 | 2 | 2 | 1 | 2 | 1 | 1 | 3 | It is a generic stem-to-ending tree diagram with small boxes, thin arrows and tiny labels on a plain backdrop, with nothing illustrated that relates to speaking or Spanish and with floating labels like -áis and -amos sitting awkwardly near the arrows. |
| doppler | 36 | 3 | 3 | 2 | 3 | 2 | 2 | 2 | The scene is a generic graph with dots standing in for the ambulance and listener (no recognisable ambulance), the wave rings are crowded into a clumsy fan at the front with a cut-off bottom edge, and the backdrop is a generic hill landscape that doesn't suit the topic. |
| magellan | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The scene is a sparse diagram of small label boxes and thin arrows on a faint generic map, with no clear hero, a tiny ship, and a route that crosses over the Strait and Brazil labels, so it reads as a flowchart rather than an illustrated voyage. |

## Failures

- **silk-road**, attempt 1:
  - Step 1: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 2: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 3: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 4: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
  - Step 5: The link from "samarkand" to "baghdad" runs through "w". Move "w" off the line between them, or bend the link.
- **korean-blocks**, attempt 1:
  - Step 1: Text "Block" and text "한" overlap by 33 x 3 units. Move one of them.
  - Step 2: Text "Block" and text "글" overlap by 33 x 3 units. Move one of them.
  - Step 3: Text "Block" and text "한글" overlap by 40 x 3 units. Move one of them.
- **dns-lookup**, attempt 1:
  - Step 7: Token "msg" travels from "ns" to "browser", but no link joins them. Add Link('ns', 'browser').
- **spanish-verbs**, attempt 1:
  - compile: CompileError: Member "id" is not defined for type Node at "n.id" (file your file)
- **magellan**, attempt 1:
  - Step 1: Two things have the id "ship"; every id in a scene must be unique.
  - Step 1: The link from "strait" to "pac" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 2: Two things have the id "ship"; every id in a scene must be unique.
  - Step 2: The link from "strait" to "pac" runs through "globe". Move "globe" off the line between them, or bend the link.
  - Step 3: Two things have the id "ship"; every id in a scene must be unique.
