# Visual eval: lib-5

- **Guide**: `guide.md`; **model**: anthropic/claude-haiku-5.5 (OpenRouter, reasoning effort low)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 19 of 20
- **Passing after one repair**: 19 of 20
- **Time to first frame**, search included (passing): median 10.3 s, worst 19.0 s; all requests: median 11.0 s, worst 19.0 s
- **Model call** (with its search turns): median 10.1 s, worst 18.3 s
- **Model stages** (every answer): thinking median 7.7 s, worst 15.3 s; writing median 2.0 s, worst 3.2 s; output tokens median 2456, worst 4273, of which thinking median 1607, worst 3084
- **Lookup** before the model (EmbeddingGemma): entries offered for 8 of 20, used in 5 of those; 24 ms median, 137 ms worst
- **Search**: 1 of 20 searched, 1 searches; search tool time per request 27.38 ms at most
- **Library used** in the final visual: 5 of 20 (look median 46); fallback to basic parts: 15 (look median 43)
- **Lines written** (final attempt): median 47
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 43, lowest 29, highest 75

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 8 of 11
- **Passing after one repair**: 10 of 11
- **Time to first frame**, search included (passing): median 12.0 s, worst 20.1 s; all requests: median 12.0 s, worst 20.1 s
- **Model call** (with its search turns): median 9.6 s, worst 16.2 s
- **Model stages** (every answer): thinking median 7.5 s, worst 14.9 s; writing median 2.1 s, worst 3.5 s; output tokens median 2221, worst 3595, of which thinking median 1280, worst 2882
- **Lookup** before the model (EmbeddingGemma): entries offered for 3 of 11, used in 1 of those; 19 ms median, 272 ms worst
- **Search**: 0 of 11 searched, 0 searches; search tool time per request -
- **Library used** in the final visual: 1 of 11 (look median 46); fallback to basic parts: 10 (look median 39)
- **Lines written** (final attempt): median 43
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 39, lowest 29, highest 46

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| projectile | seen | no |  (18 ms) |  | pass | - | 43 | 12.7 | 987 | 563 | 194 | 299 | 14.8 | 56 |
| circuit | seen | no |  (18 ms) |  | pass | - | 46 | 7.5 | 212 | 411 | 139 | 52 | 8.3 | 47 |
| tcp-handshake | seen | no |  (25 ms) |  | pass | - | 39 | 6.8 | 69 | 6 | 126 | 18 | 7.0 | 43 |
| animal-cell | seen | no | neuron 0.37 (137 ms) |  | pass | - | 43 | 5.9 | 220 | 26 | 426 | 149 | 6.9 | 30 |
| heart | seen | yes | human-heart 0.49 (118 ms) |  | pass | - | 61 | 4.2 | 212 | 18 | 247 | 19 | 4.9 | 50 |
| water-molecule | seen | yes | water-molecule 0.58, caffeine-molecule 0.34 (106 ms) |  | pass | - | 75 | 3.3 | 153 | 15 | 311 | 37 | 3.9 | 39 |
| methane-combustion | seen | no |  (94 ms) |  | pass | - | 32 | 18.3 | 97 | 346 | 148 | 21 | 19.0 | 60 |
| ww2-timeline | seen | no |  (31 ms) |  | pass | - | 36 | 7.4 | 82 | 12 | 289 | 19 | 7.8 | 65 |
| silk-road | seen | yes | laden-camel 0.43, world-map-continents 0.36 (39 ms) |  | pass | - | 43 | 12.9 | 108 | 17 | 184 | 25 | 13.3 | 39 |
| quadratic | seen | no |  (43 ms) |  | pass | - | 36 | 12.0 | 61 | 345 | 107 | 13 | 12.5 | 55 |
| pythagoras | seen | no |  (22 ms) |  | pass | - | 36 | 12.0 | 89 | 30 | 113 | 12 | 12.2 | 58 |
| two-dice | seen | no |  (19 ms) |  | pass | - | 54 | 8.9 | 59 | 310 | 150 | 14 | 9.4 | 42 |
| bubble-sort | seen | no | fan-of-playing-cards 0.33 (19 ms) |  | pass | - | 50 | 10.6 | 54 | 5 | 265 | 11 | 11.0 | 74 |
| bfs | seen | no | maze-grid 0.41 (24 ms) |  | pass | - | 39 | 12.5 | 65 | 379 | 236 | 11 | 13.2 | 65 |
| supply-demand | seen | no |  (20 ms) |  | pass | - | 29 | 10.9 | 60 | 8 | 109 | 16 | 11.1 | 43 |
| korean-blocks | seen | yes | letter-tile-rack 0.36, hanzi-character-scroll 0.33 (24 ms) | "letter tile rack" (letter-tile-rack, river-delta) | fail | fail | 32 | 10.3 + 6.5 | 48 + 40 | 8 + 4 | 0 + 93 | 0 + 10 | 17.0 | 37 / 37 |
| sentence-tree | seen | no |  (24 ms) |  | pass | - | 46 | 15.2 | 46 | 9 | 110 | 26 | 15.4 | 42 |
| octave | seen | yes | tuning-fork 0.40, acoustic-guitar 0.32 (15 ms) |  | pass | - | 46 | 8.4 | 477 | 683 | 267 | 25 | 9.9 | 49 |
| water-cycle | seen | no |  (20 ms) |  | pass | - | 43 | 10.1 | 63 | 7 | 93 | 10 | 10.3 | 47 |
| git-branch | seen | no |  (17 ms) |  | pass | - | 43 | 9.2 | 49 | 8 | 109 | 11 | 9.4 | 42 |
| photosynthesis | held-out | no |  (22 ms) |  | pass | - | 32 | 9.6 | 51 | 4 | 83 | 8 | 9.8 | 50 |
| eye-focus | held-out | yes | human-eye 0.54 (20 ms) |  | pass | - | 46 | 9.0 | 35 | 4 | 116 | 14 | 9.2 | 37 |
| lever | held-out | no | balance-scale 0.47, piano-key-action 0.44, water-tower 0.41 (17 ms) |  | pass | - | 36 | 16.2 | 30 | 4 | 113 | 33 | 16.4 | 40 |
| dns-lookup | held-out | no |  (18 ms) |  | pass | - | 32 | 10.9 | 42 | 13 | 222 | 9 | 11.2 | 67 |
| epidemic | held-out | no |  (19 ms) |  | fail | pass | 39 | 9.6 + 5.5 | 69 + 43 | 147 + 18 | 0 + 144 | 0 + 14 | 15.5 | 60 / 62 |
| moon-phases | held-out | no |  (19 ms) |  | pass | - | 36 | 8.2 | 43 | 3 | 145 | 11 | 8.4 | 27 |
| binary-search | held-out | no | sorted-bookshelf 0.36 (272 ms) |  | pass | - | 46 | 7.1 | 48 | 4 | 147 | 12 | 7.6 | 40 |
| french-revolution | held-out | no |  (18 ms) |  | pass | - | 39 | 11.8 | 48 | 11 | 160 | 9 | 12.0 | 43 |
| spanish-verbs | held-out | no |  (21 ms) |  | fail | fail | 39 | 8.8 + 7.0 | 47 + 39 | 21 + 15 | 0 + 0 | 0 + 0 | 15.9 | 51 / 51 |
| doppler | held-out | no |  (19 ms) |  | fail | pass | 46 | 14.2 + 5.5 | 41 + 42 | 7 + 5 | 95 + 62 | 9 + 9 | 20.1 | 42 / 41 |
| magellan | held-out | no |  (21 ms) |  | pass | - | 29 | 15.6 | 46 | 6 | 188 | 10 | 15.9 | 67 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| projectile | 43 | 3 | 2 | 3 | 3 | 2 | 3 | 3 | The ball is only a tiny dot at the landing point and there is no launcher, cannon or hero object, so the scene reads as a generic chart with a thin arc and small axis labels rather than an illustration of a ball being launched. |
| circuit | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The circuit is a thin-line schematic of small components with a large empty middle, the resistor sits awkwardly in the bottom-left corner overlapping the flask silhouette and its label crowds the bench edge, and the loop is not clearly closed (battery-to-switch wire and resistor wire to the bulb look disconnected), so it reads as a generic diagram rather than a rich illustration. |
| tcp-handshake | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The scene is just a small laptop and server joined by a thin line on a generic city skyline, with no packets or handshake steps shown, so it feels like generic boxes rather than an illustration of the TCP handshake, and the laptop label overlaps the skyline and the day render looks washed out. |
| animal-cell | 43 | 3 | 3 | 3 | 3 | 3 | 2 | 2 | The Golgi apparatus, the topic's hero, is small and overlaps the edge of the endoplasmic reticulum blob with a cramped label, while the nucleus and mitochondrion are equally prominent and the backdrop is a generic blurry bokeh unrelated to the inside of a cell. |
| heart | 61 | 3 | 4 | 4 | 3 | 4 | 3 | 3 | The heart is only moderately sized, with the lungs, body figure and flow arrows drawn small and thin around it, and the aorta label and arrow paths overlap the vessels, so the scene feels sparse and slightly cluttered, with a generic backdrop that doesn't suggest the inside of a body. |
| water-molecule | 75 | 4 | 5 | 4 | 4 | 4 | 3 | 4 | The lab-wall tile backdrop is generic and only faintly suggests a bench, and the small partial-charge markers and the side panel's small labels are comparatively weak against the large, glowing molecule. |
| methane-combustion | 32 | 2 | 2 | 3 | 3 | 2 | 2 | 2 | The scene is just three small ball-and-stick molecules scattered on a generic brick-wall backdrop with a floating stat panel, leaving large empty areas, no clear hero, and the products shown don't match the topic's methane combustion (CO2 + 2 H2O is shown with a caption stating the wrong molecule layout and an awkward, unbalanced arrangement). |
| ww2-timeline | 36 | 2 | 2 | 2 | 3 | 2 | 3 | 3 | The scene is a small row of dots on a thin timeline in the middle of a mostly empty stage, with a generic faint map backdrop and no hero illustration, so it reads as a plain diagram rather than a crafted WWII scene. |
| silk-road | 43 | 2 | 3 | 3 | 3 | 2 | 3 | 3 | The route is drawn as five small, evenly weighted buildings with tiny arrows across a mostly empty stage, and the camel with its silk bundle sits detached below as a separate small element, so the scene reads as a generic diagram rather than a full map-based illustration of the Silk Road. |
| quadratic | 36 | 3 | 2 | 2 | 3 | 3 | 2 | 2 | The curve ends in an odd flat clipped plateau at the top right, the vertex and root dots are small with no clear hero, and the generic starry or sky backdrop and thin-line graph feel like a plain diagram rather than an illustrated scene. |
| pythagoras | 36 | 3 | 3 | 2 | 3 | 3 | 1 | 2 | The backdrop is a generic gradient (stars in night, plain sky in day) unrelated to the topic, and the squares are thin flat outlines with the c² square drawn as a skewed shape that overlaps the triangle edge and has misaligned, tiny labels. |
| two-dice | 54 | 3 | 4 | 3 | 4 | 2 | 2 | 4 | It is a plain bar chart on a generic gradient backdrop with no dice or other illustration of the topic, so the fit and setting are weak and the bars leave the top right and middle of the stage empty. |
| bubble-sort | 50 | 3 | 3 | 3 | 4 | 2 | 2 | 4 | The bars are a generic bar chart that could depict any data, set against a plain gradient backdrop with no bubble-sort-specific illustration or topic-fitting setting. |
| bfs | 39 | 2 | 2 | 3 | 3 | 2 | 2 | 4 | It is a generic tree diagram of small circles and thin lines on a plain gradient backdrop, with no illustration tied to graph search, and the nodes carry equal weight with a small info panel and tiny controls. |
| supply-demand | 29 | 3 | 2 | 1 | 3 | 2 | 1 | 3 | It is a plain line chart on a generic starry or sky gradient backdrop with thin lines, a tiny equilibrium dot and no illustrated subject, so depth, fit and setting are weak (the night starfield is unrelated to economics). |
| korean-blocks | 32 | 2 | 3 | 3 | 2 | 2 | 2 | 2 | The scene is a generic row of identical tiles on a shelf with hair-thin leader lines to tiny jamo labels that are cramped and crossing, so the letters never visibly combine into a 한 block and the scene could be about anything. |
| sentence-tree | 46 | 3 | 2 | 2 | 4 | 3 | 2 | 4 | The tree is a plain diagram of small boxes and thin arrows on a generic gradient backdrop with no clear hero element, so it lacks illustrated depth and a topic-specific setting. |
| octave | 46 | 2 | 3 | 3 | 3 | 3 | 3 | 3 | The two small tuning forks sit in a large empty stage with a generic tile-wall backdrop, and the tiny concentric rings and small labels make the sound waves feel under-illustrated and underscaled. |
| water-cycle | 43 | 3 | 2 | 3 | 3 | 3 | 3 | 2 | The scene has no single hero subject, and the sea is a flat outlined blob with the river as a small pill label, while the 'Cloud' and 'rain' labels collide with the cloud and arrow (and in the day render a stray background cloud sits behind the label), so it reads as a loose diagram rather than a polished illustration. |
| git-branch | 43 | 3 | 2 | 3 | 3 | 3 | 2 | 3 | The scene is a small, generic node-and-line diagram with no clear hero, tiny labels like 'branch' and 'merge', and a generic backdrop that doesn't evoke a git or code setting, leaving much of the stage empty. |
| photosynthesis | 32 | 2 | 3 | 2 | 3 | 2 | 2 | 2 | The leaf is a plain flat green shape with thin arrows and small labels in a generic hills backdrop, with no roots, stem or leaf detail, and the cloud overlaps the 'Air (CO2)' label and crowds the Water label, so it reads as a generic diagram rather than an illustrated leaf. |
| eye-focus | 46 | 2 | 3 | 3 | 3 | 4 | 2 | 3 | The eye is small in the middle of a mostly empty stage with a generic bokeh backdrop, and the lens and rays are tiny and cramped, with the Lens label line crossing the cornea and ray area. |
| lever | 36 | 2 | 3 | 3 | 3 | 2 | 2 | 2 | The lever is a thin floating arc with no visible plank or fulcrum contact, a small figure and a box sit in a mostly empty generic gradient, so it reads as a loose diagram rather than a real lever illustration. |
| dns-lookup | 32 | 2 | 2 | 2 | 3 | 2 | 2 | 3 | The scene is a generic diagram of small server icons and thin arrows on a stock city skyline, with no clear hero object and a setting unrelated to DNS. |
| epidemic | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | It is a standard line chart with thin curves and small labels over a generic city-skyline backdrop, with no illustrated epidemic subject (people, crowd, or spreading infection) and the building silhouettes unrelated to the data. |
| moon-phases | 36 | 2 | 2 | 3 | 3 | 2 | 3 | 2 | The Moon is a tiny, fully lit disc with no visible phase, orbit path or light rays, so the scene doesn't actually show the last quarter, and in the day render the Moon nearly disappears into the pale background. |
| binary-search | 46 | 3 | 3 | 3 | 3 | 2 | 2 | 4 | It is a generic bar chart on a plain gradient backdrop with small, thin labels, so nothing about it shows binary search as an illustrated subject and the highlighted green bar is the only focal cue. |
| french-revolution | 39 | 2 | 3 | 3 | 3 | 2 | 3 | 2 | The generic star labeled 'Napoleon' is the hero but says nothing about the French Revolution, while the tiny timeline dots, cramped overlapping labels (Bastille/Rights, Republic/Terror) and the Revolution bar crowd the bottom strip of an otherwise empty stage. |
| spanish-verbs | 39 | 3 | 3 | 2 | 3 | 2 | 2 | 3 | The scene is a generic hub-and-spoke diagram of small bubbles and thin arrows on a plain starry/sky gradient, with no illustration of speaking or the verb and with small labels, so it lacks depth, topic fit and setting. |
| doppler | 46 | 3 | 3 | 3 | 4 | 2 | 3 | 2 | The ambulance is just a small rounded rectangle buried in a giant blob of concentric circles that clips the left edge area and reads as a generic purple disc rather than a recognisable ambulance with sound waves, so the subject is unrecognisable and the scene feels crude. |
| magellan | 29 | 2 | 2 | 2 | 3 | 2 | 2 | 2 | The scene is a generic node-and-line diagram of small pill labels on a faint, indistinct map backdrop with no ships, recognisable coastlines or hero object, and the route lines cross awkwardly (e.g. the Victoria line cuts through the Brazil/Strait links) while the Cape of Good Hope sits oddly placed near South America. |

## Failures

- **korean-blocks**, attempt 1:
  - Step 1: Value "Parts" "consonant, vowel, consonant" has 27 characters; keep it to 24 or shorten it.
- **korean-blocks**, attempt 2:
  - Step 2: Text "Block" and text "한" overlap by 33 x 3 units. Move one of them.
  - Step 2: Text "Parts" and text "ㅎ + ㅏ + ㄴ" overlap by 38 x 3 units. Move one of them.
  - Step 3: Text "Block" and text "글" overlap by 33 x 3 units. Move one of them.
  - Step 3: Text "Parts" and text "ㄱ + ㅡ + ㄹ" overlap by 38 x 3 units. Move one of them.
- **epidemic**, attempt 1:
  - Step 1: Line "s" needs at least 2 points.
  - Step 1: Line "i" needs at least 2 points.
  - Step 1: Line "r" needs at least 2 points.
  - Step 1 with beta = 0.10: Line "s" needs at least 2 points.
  - Step 1 with beta = 0.10: Line "i" needs at least 2 points.
- **spanish-verbs**, attempt 1:
  - Step 1: Things "e2" and "e5" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "e2" and "e5" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "e2" and "e5" overlap. Move them further apart (their "at" values are too close).
  - Step 4: Things "e2" and "e5" overlap. Move them further apart (their "at" values are too close).
  - Step 5: Things "e2" and "e5" overlap. Move them further apart (their "at" values are too close).
- **spanish-verbs**, attempt 2:
  - Step 1: Things "e0" and "e1" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "e3" and "e4" overlap. Move them further apart (their "at" values are too close).
  - Step 1: Things "e4" and "e5" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "e0" and "e1" overlap. Move them further apart (their "at" values are too close).
  - Step 2: Things "e3" and "e4" overlap. Move them further apart (their "at" values are too close).
- **doppler**, attempt 1:
  - Step 1: Text "Ambulance" has a contrast of 1.5:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
  - Step 2: Text "Ambulance" has a contrast of 1.4:1 against what is behind it; it needs 4.5:1. Use the palette ink for its role, or move it onto a calmer area.
