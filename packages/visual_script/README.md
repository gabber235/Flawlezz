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
