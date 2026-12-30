# New behavior during a lesson

A model describes a small calculation as data, a **recipe**. Flawlezz checks it, evaluates it in a separate isolate and records the result in the scene. The recipe never contains code. See the [plan](../../../../../docs/rewrite/composition.md#improvisation-and-the-shared-collection) for why. This path is experimental and no lesson uses it yet.

| File                            | Purpose                                                       |
| ------------------------------- | ------------------------------------------------------------- |
| `recipe.dart`                   | The format, its limits and its validation                     |
| `operations.dart`, `units.dart` | The approved operations and units                             |
| `supervisor.dart`               | One replaceable isolate with a time limit and a bounded queue |
| `vetting.dart`                  | Checks an untrusted description                               |
| `calculator.dart`               | Evaluates recipes for a live scene                            |
| `collection.dart`               | Review, versions and merging for recipes everyone shares      |

## Use it in a lesson

```dart
final recorded = RecordedRecipes();
final session = SceneSession(
  {...builtIn, ...recorded.definitions},
  parts,
  memories: {...builtInMemories, ...recorded.memories},
);
final worker = Supervisor(evaluateRecipe);
final calculator = Calculator(session, worker, recorded);

// Prepare before asking the model.
final ticket = session.prepare(bindings: {'meter'});
final source = await askModel();

if (await Vetting.start(source).verdict case Done(value: final recipe)) {
  calculator.define(recipe.localKind, recipe);
  final added = await calculator.add('tone', recipe.localKind, {
    'reading': const Ref('meter', 'amps'),
  }, ticket: ticket);
}
```

- **After every committed change** and after a gesture, call `calculator.settle()`. It returns the parts it could not bring up to date.
- **While dragging**, call `calculator.shown('tone')` to let sound or a drawing follow. It writes nothing.
- **On interruption or leaving**, call `calculator.cancel()`. Close the `Supervisor` when its last session ends.
- **To save**, store each used `recipe.source` by kind beside the scene. To restore, parse them into a `RecordedRecipes` and pass its definitions and memories to `SceneSession.restore`. The last results show without evaluating anything.

## What to rely on

- **One change.** `add` commits a single part with its first result. A stale ticket, a gesture or a failed calculation leaves the scene untouched. Later results go into the memory of that part, so they add no history and never block an undo.
- **No old result passes for a new one.** A result is stored only if its inputs still equal what the part reads. When an input moves, the outputs keep their last value and the reading `isCurrent` is false until the new result arrives. Silence or dim whatever depends on it. An input that is missing or does not fit makes the outputs a `Problem` immediately.
- **Failure stays small.** A hang costs its own request and the isolate, which is replaced for the next request. A crash or an unusable answer does the same. The last result stays.

| `Refusal`                    | What the host can do                      |
| ---------------------------- | ----------------------------------------- |
| `invalid`                    | Give the message to the author            |
| `unavailable`                | Explain the missing or unsuitable reading |
| `stale`                      | Drop or plan again                        |
| `held`                       | Ask again after the gesture               |
| `busy`, `timedOut`, `failed` | Keep the scene and carry on without it    |
| `cancelled`                  | Nothing                                   |

`Recipe.fixtureDefinitions` evaluates synchronously wherever the scene is read. It exists for retained lessons under review and for tests. Never use it for a recipe in a lesson.

## Limits

- Dart cannot cap the memory of an isolate. The bound comes from the recipe: at most 16,384 characters and 32 steps, no loops, text or collections.
- Delivering a result calls `session.advance(Duration.zero)`, so other parts with memory also take a step in which no time passes. A part that records a result sees it one step later.
- Cancelling a running calculation drops its answer at once. The isolate finishes it or runs into the time limit.
- `shown` calculates one part. A recipe that follows another recipe sees that one's last committed result during a drag.
