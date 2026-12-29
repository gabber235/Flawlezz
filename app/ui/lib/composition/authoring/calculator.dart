/// Evaluates recipes for a live scene, outside the isolate that shows it.
library;

import '../engine.dart';
import 'recipe.dart';
import 'supervisor.dart';

/// What a recipe part remembers. A recipe can never use these names, since
/// its own start with a small letter.
const _result = '_result';

/// The reading that tells whether a recipe part's outputs belong to its
/// present inputs. False while a new result is being calculated.
const isCurrent = '_current';

/// The recipes of one scene, by kind, in the form a session accepts.
///
/// A scene never evaluates them. Outputs look up the result the part
/// remembers. An input that is unavailable, out of range or measured in
/// something else makes them a [Problem] immediately. An input that merely
/// moved leaves the last result in place with [isCurrent] false: a problem
/// there would make the engine refuse the learner's undo.
final class RecordedRecipes {
  RecordedRecipes([Map<String, Recipe> recipes = const {}])
    : _recipes = {...recipes};

  final Map<String, Recipe> _recipes;

  /// The result being delivered, for the parts it belongs to.
  ({String kind, Map<String, Object> result})? _arriving;

  /// Pass both to the session, also when restoring a saved one.
  Definitions get definitions => {
    for (final e in _recipes.entries) e.key: _outputs(e.value),
  };

  Map<String, Memory> get memories => {
    for (final e in _recipes.entries) e.key: _memory(e.key, e.value),
  };

  Map<String, Object Function(Read)> _outputs(Recipe recipe) => {
    for (final output in recipe.outputs.keys)
      output: (read) {
        for (final name in recipe.inputsOf(output)) {
          recipe.fit(name, read(name));
        }
        return switch (read(_result)) {
          {'outputs': final Map outputs} when outputs[output] is Quantity =>
            outputs[output] as Object,
          _ => throw const Problem('This has not been calculated'),
        };
      },
    isCurrent: (read) => _belongs(recipe, read(_result), read),
  };

  /// Remembers a result only while a [Calculator] delivers it, and only if it
  /// was calculated from what the part reads at that moment. A result depends
  /// on nothing else, so it can never arrive in the wrong place.
  Memory _memory(String kind, Recipe recipe) => Memory(
    initial: const {_result: <String, Object>{}},
    step: (read, _) {
      final arriving = _arriving;
      if (arriving == null || arriving.kind != kind) return const {};
      try {
        return _belongs(recipe, arriving.result, read)
            ? {_result: arriving.result}
            : const {};
      } on Problem {
        return const {};
      }
    },
  );
}

bool _belongs(Recipe recipe, Object result, Read read) => switch (result) {
  {'given': final Map given} => recipe.inputs.keys.every(
    (name) =>
        given[name] is Quantity &&
        recipe.fit(name, given[name] as Object) == recipe.fit(name, read(name)),
  ),
  _ => false,
};

/// The work for a [Supervisor] that serves calculators.
Object? evaluateRecipe(Object? request) {
  final (recipe, given) = request as (Recipe, Map<String, Quantity>);
  return {
    for (final output in recipe.outputs.keys)
      output: recipe.observe(output, given),
  };
}

/// Keeps the recipe parts of one session calculated.
///
/// It has no authority of its own: adding a part needs the ticket that was
/// prepared for the proposal. Later results go into the memory of the part,
/// so they add no history and never stand in the way of undoing anything.
///
/// The caller owns the [Supervisor] and may share it between sessions.
final class Calculator {
  /// [_recorded] supplied the definitions and memories the session has.
  Calculator(this._session, this._worker, this._recorded);

  static const _attempts = 3;

  final SceneSession _session;
  final Supervisor _worker;
  final RecordedRecipes _recorded;

  Map<String, Recipe> get _recipes => _recorded._recipes;

  /// The latest calculation for each part. A newer one replaces it.
  final _running = <String, Task>{};

  /// Makes [recipe] available in the running scene as [kind].
  void define(String kind, Recipe recipe) {
    _session.define(
      {kind: _recorded._outputs(recipe)},
      memories: {kind: _recorded._memory(kind, recipe)},
    );
    _recipes[kind] = recipe;
  }

  /// Calculates a new part and adds it with its first result as one change.
  ///
  /// Each input is a [Quantity] or a [Ref]. [ticket] is the one prepared
  /// before asking the model. If an input moves meanwhile, the calculation is
  /// repeated and the ticket decides whether the proposal still holds.
  Future<Result<Change>> add(
    String id,
    String kind,
    Map<String, Object> inputs, {
    required Ticket ticket,
  }) async {
    final recipe = _recipes[kind];
    if (recipe == null) {
      return Refused(Refusal.invalid, 'There is no recipe for $kind');
    }
    if (inputs.length != recipe.inputs.length ||
        !inputs.keys.every(recipe.inputs.containsKey) ||
        !inputs.values.every((v) => v is Ref || v is Quantity)) {
      return Refused(
        Refusal.invalid,
        '$kind takes ${recipe.inputs.keys.join(', ')}, '
        'each a measurement or a reference to one',
      );
    }
    for (var attempt = 0; attempt < _attempts; attempt++) {
      if (_session.parts.containsKey(id)) {
        return Refused(Refusal.invalid, '"$id" is already in the scene');
      }
      final Map<String, Quantity> given;
      try {
        given = _committed(recipe, inputs, _claim(inputs));
      } on Problem catch (problem) {
        return Refused(Refusal.unavailable, problem.message);
      }
      switch (await _calculate(id, recipe, given)) {
        case final Refused refused:
          return refused;
        case Done(value: final outputs):
          // The result depends on nothing but these values, so comparing
          // them is enough. The ticket guards everything else.
          if (!_still(
            given,
            () => _committed(recipe, inputs, _claim(inputs)),
          )) {
            continue;
          }
          return _deliver(
            () => _session.edit({
              id: Part(
                kind,
                inputs,
                memory: {
                  _result: {'given': given, 'outputs': outputs},
                },
              ),
            }, ticket: ticket),
          );
      }
    }
    return _keptMoving;
  }

  /// Brings the outputs of part [id] up to date with its committed inputs.
  ///
  /// The last result stays in place unless this succeeds.
  Future<Result<Map<String, Quantity>>> refresh(String id) async {
    for (var attempt = 0; attempt < _attempts; attempt++) {
      if (_session.dragging) return _held;
      final part = _session.parts[id];
      final recipe = _recipes[part?.kind];
      if (part == null || recipe == null) {
        return Refused(Refusal.stale, '"$id" is no longer a recipe part');
      }
      final inputs = _inputs(recipe, part);
      final Map<String, Quantity> given;
      try {
        given = _committed(recipe, inputs, _claim(inputs));
      } on Problem catch (problem) {
        return Refused(Refusal.unavailable, problem.message);
      }
      switch (await _calculate(id, recipe, given)) {
        case final Refused refused:
          return refused;
        case Done(value: final outputs):
          if (_session.dragging) return _held;
          final delivered = _deliver(() => _arrive(part.kind, given, outputs));
          if (delivered is Refused) return delivered;
          if (_session.read(id, isCurrent) == true) return Done(outputs);
      }
    }
    return _keptMoving;
  }

  /// Refreshes every part whose inputs moved, including parts that follow
  /// other recipe parts.
  ///
  /// Call it after each committed change and after a gesture. Returns what
  /// could not be brought up to date.
  Future<Map<String, Refused>> settle() async {
    final refused = <String, Refused>{};
    // Each round settles at least one more link of a chain.
    for (var round = _session.parts.length; round > 0; round--) {
      final moved = [
        for (final MapEntry(key: id, value: part) in _session.parts.entries)
          if (_recipes.containsKey(part.kind) &&
              !refused.containsKey(id) &&
              _session.read(id, isCurrent) == false)
            id,
      ];
      if (moved.isEmpty) break;
      for (final id in moved) {
        if (await refresh(id) case final Refused why) refused[id] = why;
      }
    }
    return refused;
  }

  /// Calculates part [id] for the scene as shown, including a drag, and
  /// writes nothing. Use it to let sound or a drawing follow a gesture.
  ///
  /// Refused as stale when the shown inputs have moved on. A newer call for
  /// the same part cancels this one.
  Future<Result<Map<String, Quantity>>> shown(String id) async {
    final recipe = _recipes[_session.parts[id]?.kind];
    if (recipe == null) {
      return Refused(Refusal.stale, '"$id" is no longer a recipe part');
    }
    Map<String, Quantity> now() => {
      for (final name in recipe.inputs.keys)
        name: _fitting(recipe, name, _session.read(id, name)),
    };
    final Map<String, Quantity> given;
    try {
      given = now();
    } on Problem catch (problem) {
      return Refused(Refusal.unavailable, problem.message);
    }
    final result = await _calculate(id, recipe, given);
    return result is Refused || _still(given, now)
        ? result
        : const Refused(Refusal.stale, 'The scene has moved on');
  }

  /// Cancels everything outstanding, for an interruption or on leaving.
  void cancel() {
    for (final task in _running.values.toList()) {
      task.cancel();
    }
    _running.clear();
  }

  static const _held = Refused(
    Refusal.held,
    'The learner is holding the scene',
  );

  static const _keptMoving = Refused(
    Refusal.stale,
    'The inputs kept changing during the calculation',
  );

  Future<Result<Map<String, Quantity>>> _calculate(
    String id,
    Recipe recipe,
    Map<String, Quantity> given,
  ) async {
    _running[id]?.cancel();
    final task = _running[id] = _worker.run((recipe, given));
    final result = await task.result;
    if (identical(_running[id], task)) _running.remove(id);
    return switch (result) {
      final Refused refused => refused,
      Done(value: final Map<String, Quantity> outputs)
          when recipe.offers(outputs) =>
        Done(outputs),
      Done() => const Refused(
        Refusal.failed,
        'The calculation gave an unusable answer',
      ),
    };
  }

  void _arrive(
    String kind,
    Map<String, Quantity> given,
    Map<String, Quantity> outputs,
  ) {
    _recorded._arriving = (
      kind: kind,
      result: {'given': given, 'outputs': outputs},
    );
    try {
      _session.advance(Duration.zero);
    } finally {
      _recorded._arriving = null;
    }
  }

  /// Observes the committed scene, also during a drag.
  Ticket _claim(Map<String, Object> inputs) =>
      _session.prepare(claims: inputs.values.whereType<Ref>().toSet());
}

Map<String, Object> _inputs(Recipe recipe, Part part) => {
  for (final name in recipe.inputs.keys) name: ?part.inputs[name],
};

/// The values of [inputs] that [ticket] observed. Throws [Problem].
Map<String, Quantity> _committed(
  Recipe recipe,
  Map<String, Object> inputs,
  Ticket ticket,
) => {
  for (final name in recipe.inputs.keys)
    name: _fitting(recipe, name, switch (inputs[name]) {
      final Ref ref => ticket.readings[ref]!,
      final Object value => value,
      null => Problem('"$name" is missing'),
    }),
};

Quantity _fitting(Recipe recipe, String name, Object value) {
  if (value is Problem) throw value;
  recipe.fit(name, value);
  return value as Quantity;
}

bool _still(Map<String, Quantity> given, Map<String, Quantity> Function() now) {
  try {
    final values = now();
    return given.entries.every((e) => values[e.key] == e.value);
  } on Problem {
    return false;
  }
}

Result<T> _deliver<T>(T Function() write) {
  try {
    return Done(write());
  } on SceneConflict catch (conflict) {
    return Refused(switch (conflict.reason) {
      ConflictReason.held => Refusal.held,
      ConflictReason.stale || ConflictReason.laterWork => Refusal.stale,
      ConflictReason.readOnly => Refusal.unavailable,
      ConflictReason.invalid || ConflictReason.tooLarge => Refusal.invalid,
    }, conflict.message);
  }
}
