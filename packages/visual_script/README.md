# visual_script

Runs visuals that the tutor (a model) writes as Dart, and measures how well that works.

- `lib/src/bridge.dart` exposes the kit's visual data model (`package:visual_kit/board.dart`) to interpreted code as `package:visual/visual.dart`, with dart_eval 1.0.2. Tutor code only constructs plain data, so the bridge is one generic wrapper and a declaration table.
- `lib/src/guard.dart` rewrites tutor code so every loop and function ticks a budget: one call into a visual may make 200,000 loop turns and calls (a rich frame uses about 3,000; an endless loop is stopped in about half a second), with a 2 s wall clock backstop. Counting work instead of time means a busy machine never stops correct code. Ported from the dart_eval spike.
- `lib/src/script.dart` checks imports (only `package:visual/visual.dart` and `dart:math`), compiles, and gives the kit a `Board`: `Script.compile(source).board()`.

```dart
final board = Script.compile(source).board();
final problems = board.check();          // self check: data, every step, both layouts
if (problems.isEmpty) {
  VisualCard(controller: SceneController(board.spec), scene: board.build);
}
```

## The eval

`eval/` asks a model for a visual for each of the 20 requests in `eval/requests.json` (physics, networking, biology, chemistry, history, maths, algorithms, economics, language, music, geography, a software tool), then for each answer: compiles it, runs the self check, shows every step on a desktop stage and runs the layout check on its pixels, and on any failure sends the problems back for one repair round. It records the time of every stage, the lines written and every failure, and renders the last step at night and by day.

```sh
cd packages/visual_script
EVAL_RUN=after flutter test eval/run_eval_test.dart          # the declarative guide (eval/guide.md)
EVAL_RUN=before EVAL_GUIDE=guide_before.md flutter test eval/run_eval_test.dart   # drawing only
EVAL_RUN=replay EVAL_REPLAY=after flutter test eval/run_eval_test.dart          # same answers, current kit
```

Settings: `EVAL_MODEL` (default `haiku`), `EVAL_EFFORT` (default `low`), `EVAL_THINKING` (thinking token budget, default `0`), `EVAL_ONLY` (comma separated ids), `EVAL_REPAIR=0`. Each run writes `eval/runs/<run>/report.md`, `sheet.png` (every render at a glance), and per request the answers, the renders and `result.json`. The model is called through `claude -p` with no tools, from a temporary folder outside the repository, with the guide as its whole system prompt.

The guides are part of the eval: `eval/guide.md` is what the model reads, and a test compiles and checks its example.

### Results

All with `claude-haiku-5-5` through `claude -p --model haiku --effort low`, thinking budget 0, 20 requests. Time to first frame adds the model call, compile, self check, the layout check of every step and the first frame, for every attempt.

| Run | Guide and kit | First try | After one repair | Median to first frame | Worst | Median lines | Look |
|---|---|---|---|---|---|---|---|
| `before-final` | drawing only (`guide_before.md`) | 15 | 18 | 31.6 s | 71.4 s | 68 | |
| `after-2` | data model, early kit | 15 | 18 | 19.6 s | 36.8 s | 49 | |
| `after-3` | data model, label fixes | 17 | 18 | 19.8 s | 37.4 s | 53 | |
| `after-4` | data model, plain backdrop | 18 | 20 | 16.5 s | 38.1 s | 54 | 32 |
| `look-1` | settings, rich props, bigger type | 18 | 20 | 20.4 s | 42.6 s | 55 | 39 |
| `look-2` | diagrams grow further, hero heart example | 14 | 18 | 20.7 s | 39.5 s | 49 | 36 |

### Library runs

The visual library (`library/`, 54 entries built offline by a strong model and checked) with the `search_library` tool. The seen set is `eval/requests.json`; the held out set (`eval/requests_held_out.json`) was committed before the library was built and the builder never saw either set. Times include the search turn.

| Run | Set | First try | After one repair | Median to first frame | Worst | Median lines | Look | Library used |
|---|---|---|---|---|---|---|---|---|
| `look-2` (no library) | seen | 14 | 18 | 20.7 s | 39.5 s | 49 | 36 | - |
| `lib-0-held-out` (no library) | held out | 2 | 8 | 26.7 s | 37.0 s | 50 | 32 | - |
| `lib-1` | seen | 13 | 17 | 20.0 s | 40.8 s | 48 | 43 | 2 of 20 |
| `lib-1` | held out | 7 | 9 | 21.2 s | 36.3 s | 42 | 39 | 2 of 11 |
| `lib-2` (prefer a close subject) | seen | 14 | 18 | 20.7 s | 34.8 s | 46 | 39 | 5 of 20 |
| `lib-2` (prefer a close subject) | held out | 5 | 8 | 24.5 s | 37.9 s | 47 | 39 | 3 of 11 |
| `lib-3` (lookup before the model) | seen | 12 | 18 | 26.6 s | 46.3 s | 53 | 43 | 6 of 20 |
| `lib-3` (lookup before the model) | held out | 6 | 9 | 27.2 s | 52.4 s | 44 | 36 | 2 of 11 |
| `lib-3-hedge` (two first answers at once) | seen | 16 | 20 | 23.0 s | 36.7 s | 48 | 43 | 5 of 20 |
| `lib-3-hedge` (two first answers at once) | held out | 5 | 8 | 31.0 s | 54.7 s | 50 | 39 | 3 of 11 |

From `lib-3` on, the harness looks up the library before the model writes (`eval/lookup.dart`, `eval/lookup_server.py`): EmbeddingGemma 300M (q4 ONNX, 197 MB, about 50 ms a lookup with the round trip) finds the entries that fit the request, and their description, parts, usage and picture go in the first message. `search_library` (word search) stays as a tool for anything else. The method was chosen on a labelled set of 106 requests (`eval/retrieval.json`, `eval/retrieval/report.md`): 88% cross validated accuracy against 73% for the word search, Gemini embeddings 83%. Pictures of the entries add no measurable model time (`img-off`, `img-on`). Times in these rows count lookup, all attempts and all checks; the lookup needs `EVAL_LOOKUP_PYTHON` (numpy, onnxruntime, tokenizers) and `EVAL_LOOKUP_MODELS`.

Where the time goes: the model call is about 1.5 s plus 4.3 ms per output token, and 60 to 85% of the output tokens of `claude-haiku-5-5` are thinking, which `claude -p` does not switch off (`MAX_THINKING_TOKENS=0`, `alwaysThinkingEnabled` and the disable flags all leave it on; the API accepts thinking disabled for this model at effort high or below). Every `lib-3` request over 30 s needed a repair; every answer that passed first time took under 29 s. 38 of the 46 failed attempts in `lib-3` and `lib-3-hedge` were layout complaints (labels with no free spot, overlaps, links through things).

Visuals that use a library subject score higher than those that fall back to the basic parts (`lib-1`: 57 and 50 against 43 and 39; `lib-2`: 50 and 46 against 39 and 39). In `lib-2` one judge answer was unreadable, so two-dice has no score.

Look is the median score of the vision judge (`eval/judge.dart`, 0 to 100) over the night and day renders; the gallery concepts in `docs/rewrite/design/` score 61 (`eval/gallery/look.md`). The judge runs after the clock stops. One run differs from the next by a few points, so `look-1` and `look-2` are level.

The replay runs measure the kit alone on fixed answers: the first answers of `after-1` passed 3 of 20 on the kit they were written for and 17 of 20 on the kit of `replay-2`.

Known limits:

- Korean text has no glyphs in the test fonts, so the layout check reads Hangul as covered text in tests only.
- dart_eval loses the element type of `.map(...).toList()`, so such a list fails where `List<P>` is needed; the error tells the model to type its lists.
- The drawing only runs (`before`, `before-final`) pass similar counts but draw thin sketches; compare the contact sheets.
- The judge's main complaint on every run: plain diagrams on a backdrop with no illustrated hero. The model rarely picks a big rich prop even when the guide shows one.
- Timings come from a shared machine and vary with its load; the model call is most of every total.
