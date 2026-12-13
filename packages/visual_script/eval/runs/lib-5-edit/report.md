# Visual eval: lib-5-edit

- **Guide**: `guide.md`; **model**: anthropic/claude-haiku-5.5 (OpenRouter, reasoning effort low)
- **Library**: 54 entries, looked up before the model writes (EmbeddingGemma, with pictures), and searched with the search_library tool

## Seen kinds (`requests.json`)

- **Passing first try**: 4 of 6
- **Passing after one repair**: 4 of 6
- **Time to first frame**, search included (passing): median 17.8 s, worst 21.3 s; all requests: median 17.8 s, worst 26.5 s
- **Model call** (with its search turns): median 14.8 s, worst 19.1 s
- **Model stages** (every answer): thinking median 11.8 s, worst 16.8 s; writing median 2.3 s, worst 3.2 s; output tokens median 3494, worst 4876, of which thinking median 2169, worst 3898
- **Lookup** before the model (EmbeddingGemma): entries offered for 6 of 6, used in 3 of those; 64 ms median, 96 ms worst
- **Search**: 1 of 6 searched, 1 searches; search tool time per request 53.74 ms at most
- **Library used** in the final visual: 3 of 6 (look median 46); fallback to basic parts: 3 (look median 39)
- **Lines written** (final attempt): median 52
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 46, lowest 32, highest 57

![Contact sheet](sheet-seen.png)

## Held out topics (`requests_held_out.json`)

- **Passing first try**: 2 of 2
- **Passing after one repair**: 2 of 2
- **Time to first frame**, search included (passing): median 15.8 s, worst 15.8 s; all requests: median 15.8 s, worst 15.8 s
- **Model call** (with its search turns): median 15.5 s, worst 15.5 s
- **Model stages** (every answer): thinking median 13.6 s, worst 13.6 s; writing median 1.9 s, worst 1.9 s; output tokens median 3078, worst 3078, of which thinking median 2257, worst 2257
- **Lookup** before the model (EmbeddingGemma): entries offered for 2 of 2, used in 0 of those; 25 ms median, 25 ms worst
- **Search**: 1 of 2 searched, 1 searches; search tool time per request 0.22 ms at most
- **Library used** in the final visual: 0 of 2 (look -); fallback to basic parts: 2 (look median 46)
- **Lines written** (final attempt): median 46
- **Look score** (vision judge, 0 to 100; the gallery concepts score a median of 61): median 46, lowest 21, highest 46

![Contact sheet](sheet-held-out.png)

Time to first frame adds the lookup, the model call (with any search turns), compile, self check, layout check of every step and the first frame, for each attempt.

## Requests

| Request | Set | Library | Lookup | Searches | First try | After repair | Look | Model s | Compile ms | Check ms | Layout ms | Frame ms | Total s | Lines |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| animal-cell | seen | no | neuron 0.37 (20 ms) | "animal cell organelles" (laden-camel, neuron) | fail | fail | 32 | 8.5 + 5.8 | 2175 + 346 | 767 + 42 | 0 + 0 | 0 + 0 | 17.7 | 34 / 34 |
| heart | seen | yes | human-heart 0.49 (37 ms) |  | pass | - | 57 | 14.8 | 318 | 581 | 780 | 112 | 16.6 | 63 |
| silk-road | seen | yes | laden-camel 0.43, world-map-continents 0.36 (96 ms) |  | fail | fail | 46 | 18.1 + 7.2 | 257 + 215 | 662 + 47 | 0 + 0 | 0 + 0 | 26.5 | 52 / 52 |
| bubble-sort | seen | no | fan-of-playing-cards 0.33 (45 ms) |  | pass | - | 50 | 19.1 | 678 | 75 | 1227 | 192 | 21.3 | 75 |
| bfs | seen | no | maze-grid 0.41 (86 ms) |  | pass | - | 39 | 16.3 | 185 | 669 | 557 | 70 | 17.8 | 52 |
| octave | seen | yes | tuning-fork 0.40, acoustic-guitar 0.32 (64 ms) |  | pass | - | 39 | 7.3 | 226 | 18 | 205 | 31 | 7.8 | 39 |
| lever | held-out | no | balance-scale 0.47, piano-key-action 0.44, water-tower 0.41 (16 ms) | "lever fulcrum plank load" (piano-key-action, balance-scale) | pass | - | 21 | 15.5 | 40 | 13 | 146 | 44 | 15.8 | 43 |
| binary-search | held-out | no | sorted-bookshelf 0.36 (25 ms) |  | pass | - | 46 | 11.0 | 44 | 6 | 159 | 21 | 11.2 | 46 |

## Look

| Request | Look | fill | focus | depth | type | fit | setting | polish | Weakest point |
|---|---|---|---|---|---|---|---|---|---|
| animal-cell | 32 | 3 | 2 | 3 | 3 | 2 | 2 | 1 | A huge blank white circle labeled 'Endoplasmic reticulum' covers most of the cell and hides its internals, while the 'Cell membrane' label overlaps the Mitochondria and Golgi labels and the organelles are tiny and generic, so the scene looks broken and does not read as an animal cell. |
| heart | 57 | 3 | 4 | 4 | 3 | 4 | 3 | 2 | The heart sits small in the middle with the vessels and flow arrows tangled around it (arrows cross the aorta and heart, and the body and lung icons are tiny and loosely connected), so the circulation path is hard to follow and looks messy. |
| silk-road | 46 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | The map icons (castles, house, stalls) are small and scattered with thin dashed routes and an awkwardly overlapping Samarkand/Pack saddle/Dunhuang label cluster, so the route reads as generic and the camel hero sits in a corner rather than anchoring the scene. |
| bubble-sort | 50 | 3 | 3 | 3 | 3 | 3 | 2 | 4 | The scene is a generic bar chart on a plain starry or sky gradient with small value labels, so it reads as any sorting chart rather than an illustrated bubble sort scene with a hero subject and a fitting setting. |
| bfs | 39 | 3 | 2 | 3 | 3 | 2 | 2 | 3 | The scene is a generic graph of identical teal circles and thin lines on a plain gradient backdrop, with no hero subject, no illustration tied to breadth first search, and a node layout with an uneven, sparse right side. |
| octave | 39 | 2 | 3 | 3 | 3 | 2 | 2 | 3 | The tuning fork is small and sits in the left third, the 880 Hz octave and both waves the topic asks for aren't shown, and the generic brick wall with a slider panel feels like a plain diagram rather than a full illustration. |
| lever | 21 | 2 | 2 | 1 | 3 | 2 | 1 | 2 | The lever is just a thin line with a small dot and two arrows on a generic starfield/sky graph, with no illustrated plank, fulcrum or load, and the caption's '0 m' contradicts the 3.0 m load arm shown. |
| binary-search | 46 | 3 | 3 | 3 | 3 | 2 | 2 | 4 | It's a generic bar chart on a plain gradient backdrop, with the highlighted bar only slightly distinct and small number labels, so it reads as a chart rather than an illustrated scene for binary search. |

## Failures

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
  - Step 2: Things "er" and "golgi" overlap. Move them further apart (their "at" values are too close).
  - Step 3: Things "mito" and "er" overlap. Move them further apart (their "at" values are too close).
- **silk-road**, attempt 1:
  - Step 1: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 2: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 3: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 4: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 5: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
- **silk-road**, attempt 2:
  - Step 1: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 2: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 3: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
  - Step 4: The link from "dun" to "sam" runs through "c". Move "c" off the line between them, or bend the link.
