/// Review and versioning for the recipes everyone shares.
///
/// This is the validation that must precede publishing. It holds everything in
/// memory. Nothing here schedules, uploads or calls a model.
library;

import '../engine.dart';
import 'recipe.dart';
import 'units.dart';

/// How a candidate takes over from the recipe published as [kind].
final class Replacement {
  const Replacement(
    this.kind, {
    required this.inputs,
    required this.outputs,
    this.fixed = const {},
  });

  final String kind;

  /// The candidate's name for every input of [kind].
  final Map<String, String> inputs;

  /// The candidate's name for every output of [kind].
  final Map<String, String> outputs;

  /// Values for the inputs [kind] never had.
  final Map<String, Quantity> fixed;
}

/// A recipe proposed for everyone.
///
/// Use synthetic material only. A recipe holds names and numbers, but nothing
/// here can recognize that they came from a learner.
final class Candidate {
  const Candidate(
    this.recipe, {
    required this.references,
    this.replaces = const [],
  });

  final Recipe recipe;

  /// Known results from a source other than the recipe's author.
  final List<Check> references;

  /// One entry extends a recipe. Several merge overlapping ones.
  final List<Replacement> replaces;
}

/// What a kept lesson must still show.
typedef Expected = ({Ref reading, Quantity value, num within});

/// A synthetic lesson kept to notice when a change breaks earlier work.
final class RetainedLesson {
  const RetainedLesson(this.title, this.parts, this.expected);

  final String title;
  final Map<String, Part> parts;
  final List<Expected> expected;
}

/// The outcome of checking one candidate against one state of the collection.
///
/// It says nothing about teaching value, the look of a scene, its accessible
/// description or audio. Those still need a reviewer.
final class Review {
  Review._(this._collection, Candidate proposal, List<String> problems)
    : candidate = Candidate(
        proposal.recipe,
        references: List.unmodifiable([
          for (final check in proposal.references)
            (
              given: Map<String, Quantity>.unmodifiable(check.given),
              output: check.output,
              expect: check.expect,
              within: check.within,
            ),
        ]),
        // Publish only the aliases that actually passed this review, even
        // when the caller edits its working list before publishing.
        replaces: List.unmodifiable([
          for (final r in proposal.replaces)
            Replacement(
              r.kind,
              inputs: Map.unmodifiable(r.inputs),
              outputs: Map.unmodifiable(r.outputs),
              fixed: Map.unmodifiable(r.fixed),
            ),
        ]),
      ),
      problems = List.unmodifiable(problems);

  final SharedCollection _collection;
  final Candidate candidate;
  final List<String> problems;

  bool get passed => problems.isEmpty;
}

/// An immutable snapshot of every published recipe.
///
/// A version never changes or disappears. Search names move on to newer or
/// merged versions, while a saved scene keeps the exact one it was made with.
final class SharedCollection {
  SharedCollection._(this._recipes, this._names);

  static final empty = SharedCollection._(const {}, const {});

  final Map<String, Recipe> _recipes;
  final Map<String, String> _names;

  /// The recipe published as exactly [kind].
  Recipe? exact(String kind) => _recipes[kind];

  /// The current recipe for a search [name], which may have been merged into
  /// one with another name.
  Recipe? find(String name) => _recipes[_names[name]];

  /// Every version by kind, for `RecordedRecipes`.
  Map<String, Recipe> get recipes => _recipes;

  /// The sources to store beside a scene, by kind. Kinds that are not shared
  /// are left out.
  Map<String, String> pin(Iterable<Part> parts) => {
    for (final part in parts)
      if (_recipes[part.kind] case final recipe?) part.kind: recipe.source,
  };

  /// Checks [candidate] without changing anything.
  ///
  /// [lessons] must include one that uses each replaced recipe, and one that
  /// ends up using the candidate. [builtIn] and [memories] supply the other
  /// kinds those lessons need.
  Review review(
    Candidate candidate, {
    required List<RetainedLesson> lessons,
    Definitions builtIn = const {},
    Map<String, Memory> memories = const {},
  }) {
    final problems = [
      ..._version(candidate),
      ..._references(candidate),
      for (final replacement in candidate.replaces)
        ..._equivalence(candidate.recipe, replacement),
    ];
    // Moving a lesson over only makes sense once the mapping is sound.
    if (problems.isEmpty) {
      problems.addAll(_retained(candidate, lessons, builtIn, memories));
    }
    return Review._(this, candidate, problems);
  }

  /// The collection with a reviewed candidate added. Throws [StateError] when
  /// the review failed or was made for another state of the collection.
  SharedCollection publish(Review review) {
    if (!review.passed) throw StateError('This candidate did not pass review');
    if (!identical(review._collection, this)) {
      throw StateError('The collection has changed since this review');
    }
    final recipe = review.candidate.recipe;
    final kind = recipe.sharedKind;
    final replaced = {for (final r in review.candidate.replaces) r.kind};
    return SharedCollection._(
      Map.unmodifiable({..._recipes, kind: recipe}),
      Map.unmodifiable({
        for (final e in _names.entries)
          e.key: replaced.contains(e.value) ? kind : e.value,
        recipe.name: kind,
      }),
    );
  }

  Iterable<String> _version(Candidate candidate) sync* {
    final recipe = candidate.recipe;
    for (final e in _recipes.entries) {
      if (e.value.behavior == recipe.behavior) {
        yield '${e.key} already does exactly this';
      }
    }
    final replaced = <String>{};
    for (final Replacement(:kind) in candidate.replaces) {
      if (!_names.containsValue(kind)) {
        yield '$kind is not a current shared recipe';
      }
      if (!replaced.add(kind)) yield '$kind is replaced twice';
    }
    final current = find(recipe.name);
    if (current == null) {
      if (recipe.version != 1) yield 'A new name starts at version 1';
    } else if (current.name != recipe.name) {
      yield '"${recipe.name}" was merged into "${current.name}"';
    } else {
      if (recipe.version != current.version + 1) {
        yield 'The next version of "${recipe.name}" is ${current.version + 1}';
      }
      if (!replaced.contains(current.sharedKind)) {
        yield 'A new version must say how it replaces ${current.sharedKind}';
      }
    }
  }

  Iterable<String> _references(Candidate candidate) sync* {
    for (final output in candidate.recipe.outputs.keys) {
      if (!candidate.references.any((check) => check.output == output)) {
        yield 'No reference result covers "$output"';
      }
    }
    for (final check in candidate.references) {
      final failure = candidate.recipe.failure(check);
      if (failure != null) yield 'Reference result: $failure';
    }
  }

  /// Checks that [next] gives the results of the old recipe wherever that one
  /// worked.
  Iterable<String> _equivalence(Recipe next, Replacement replacement) sync* {
    final kind = replacement.kind;
    final old = _recipes[kind];
    if (old == null) return;
    var sound = true;
    String problem(String message) {
      sound = false;
      return 'Replacing $kind: $message';
    }

    if (!_sameNames(replacement.inputs.keys, old.inputs.keys)) {
      yield problem('every input must be mapped, and nothing else');
    }
    if (!_sameNames(replacement.outputs.keys, old.outputs.keys)) {
      yield problem('every output must be mapped, and nothing else');
    }
    final supplied = [...replacement.inputs.values, ...replacement.fixed.keys];
    if (supplied.length != next.inputs.length ||
        !_sameNames(supplied, next.inputs.keys)) {
      yield problem('every input of the candidate must be supplied once');
    }
    if (!sound) return;

    final fixed = <String, double>{};
    for (final MapEntry(key: name, value: amount)
        in replacement.fixed.entries) {
      final input = next.inputs[name]!;
      final unit = unitNamed(amount.unit);
      final value = amount.value * (unit?.factor ?? double.nan);
      if (unit?.dimension != input.dimension ||
          !(value >= input.range.low && value <= input.range.high)) {
        yield problem('$amount does not suit "$name"');
      } else {
        fixed[name] = value;
      }
    }
    for (final MapEntry(key: from, value: to) in replacement.inputs.entries) {
      final (was, now) = (old.inputs[from]!, next.inputs[to]!);
      if (was.dimension != now.dimension) {
        yield problem('"$from" and "$to" measure different things');
      } else if (was.range.low < now.range.low ||
          was.range.high > now.range.high) {
        yield problem('"$to" accepts less than "$from" did');
      }
    }
    for (final MapEntry(key: from, value: to) in replacement.outputs.entries) {
      if (old.outputs[from]!.unit != next.outputs[to]?.unit) {
        yield problem('"$from" and "$to" have different units');
      }
    }
    if (!sound) return;

    final origin = {for (final e in replacement.inputs.entries) e.value: e.key};
    for (final MapEntry(key: from, value: to) in replacement.outputs.entries) {
      final range = old.outputs[from]!.range;
      final size = range.low.abs() > range.high.abs()
          ? range.low.abs()
          : range.high.abs();
      for (final given in _probes(old)) {
        final was = old.compute(from, (name) => given[name]!);
        final now = next.compute(
          to,
          (name) => fixed[name] ?? given[origin[name]]!,
        );
        if (!((was - now).abs() <= 1e-9 * size)) {
          final at = given.entries.map((e) {
            final unit = old.inputs[e.key]!.unit;
            return '${e.key} ${e.value / unitNamed(unit)!.factor} $unit';
          });
          yield problem('"$to" differs from "$from" at ${at.join(', ')}');
          break;
        }
      }
    }
  }

  Iterable<String> _retained(
    Candidate candidate,
    List<RetainedLesson> lessons,
    Definitions builtIn,
    Map<String, Memory> memories,
  ) sync* {
    final kind = candidate.recipe.sharedKind;
    final available = {
      ...builtIn,
      for (final e in _recipes.entries) ...e.value.fixtureDefinitions(e.key),
      ...candidate.recipe.fixtureDefinitions(kind),
    };
    final exercised = <String>{};
    for (final lesson in lessons) {
      final moved = _moved(lesson, candidate);
      exercised
        ..addAll(lesson.parts.values.map((part) => part.kind))
        ..addAll(moved.parts.values.map((part) => part.kind));
      for (final (version, copy) in [
        ('as saved', lesson),
        if (!identical(moved, lesson)) ('moved to $kind', moved),
      ]) {
        for (final failure in _replay(copy, available, memories)) {
          yield 'Lesson "${lesson.title}" $version: $failure';
        }
      }
    }
    for (final needed in [
      for (final replacement in candidate.replaces) replacement.kind,
      kind,
    ]) {
      if (!exercised.contains(needed)) yield 'No retained lesson uses $needed';
    }
  }
}

/// Restores the exact shared recipes that were [pinned] beside a scene.
///
/// Throws [RecipeRejected] if one is damaged or no longer supported. Offer the
/// scene as a read-only record then. Never substitute a newer version.
Map<String, Recipe> restorePinned(Map<String, String> pinned) => {
  for (final MapEntry(key: kind, value: source) in pinned.entries)
    kind: switch (Recipe.parse(source)) {
      final recipe when recipe.sharedKind == kind => recipe,
      final recipe => reject('$kind holds ${recipe.sharedKind} instead'),
    },
};

bool _sameNames(Iterable<String> a, Iterable<String> b) {
  final (left, right) = (a.toSet(), b.toSet());
  return left.length == right.length && left.containsAll(right);
}

/// Fixed places to compare two recipes, in base units: every corner of the
/// input ranges, the middle, and points spread evenly in between.
Iterable<Map<String, double>> _probes(Recipe recipe) sync* {
  final inputs = recipe.inputs.entries.toList();
  Map<String, double> at(double Function(int input) part) => {
    for (final (i, e) in inputs.indexed)
      e.key: e.value.range.low * (1 - part(i)) + e.value.range.high * part(i),
  };
  for (var corner = 0; corner < 1 << inputs.length; corner++) {
    yield at((i) => (corner >> i & 1).toDouble());
  }
  yield at((_) => 0.5);
  // Fractional parts of square roots of primes never fall into step.
  const strides = [
    0.41421356237,
    0.73205080757,
    0.2360679775,
    0.64575131106,
    0.31662479036,
    0.60555127546,
  ];
  for (var n = 1; n <= 512; n++) {
    yield at((i) => n * strides[i] % 1);
  }
}

/// A copy of [lesson] that uses the candidate, or [lesson] if nothing changes.
RetainedLesson _moved(RetainedLesson lesson, Candidate candidate) {
  final by = {for (final r in candidate.replaces) r.kind: r};
  if (!lesson.parts.values.any((part) => by.containsKey(part.kind))) {
    return lesson;
  }

  Ref follow(Ref ref) {
    final outputs = by[lesson.parts[ref.part]?.kind];
    final name = outputs?.outputs[ref.name] ?? outputs?.inputs[ref.name];
    return name == null ? ref : Ref(ref.part, name);
  }

  Object move(Object value) => switch (value) {
    Ref() => follow(value),
    List() => [for (final item in value) move(item as Object)],
    Map() => {
      for (final e in value.entries) e.key as String: move(e.value as Object),
    },
    _ => value,
  };

  return RetainedLesson(
    lesson.title,
    {
      for (final MapEntry(key: id, value: part) in lesson.parts.entries)
        id: switch (by[part.kind]) {
          null => Part(part.kind, {
            for (final e in part.inputs.entries) e.key: move(e.value),
          }, memory: part.memory),
          final r => Part(candidate.recipe.sharedKind, {
            ...r.fixed,
            for (final e in part.inputs.entries)
              r.inputs[e.key] ?? e.key: move(e.value),
          }),
        },
    },
    [
      for (final e in lesson.expected)
        (reading: follow(e.reading), value: e.value, within: e.within),
    ],
  );
}

Iterable<String> _replay(
  RetainedLesson lesson,
  Definitions definitions,
  Map<String, Memory> memories,
) sync* {
  if (lesson.expected.isEmpty) yield 'nothing is expected of it';
  final SceneSession session;
  try {
    session = SceneSession(definitions, lesson.parts, memories: memories);
  } on SceneConflict catch (conflict) {
    yield conflict.message;
    return;
  }
  for (final (:reading, :value, :within) in lesson.expected) {
    final got = session.read(reading.part, reading.name);
    if (got is! Quantity ||
        got.unit != value.unit ||
        !((got.value - value.value).abs() <= within)) {
      yield '$reading should be $value but is $got';
    }
  }
}
