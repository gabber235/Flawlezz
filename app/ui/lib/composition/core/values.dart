/// The immutable data a scene is made of, and its storage form.
library;

import 'dart:collection';

/// Why a scene refused an operation. The host decides what to do from this.
enum ConflictReason {
  /// The learner is holding something. The same proposal may be tried later.
  held,

  /// The assumptions behind a proposal changed. Drop it or plan again.
  stale,

  /// Newer work builds on the change that was to be undone.
  laterWork,

  /// The proposal itself is malformed or would break something that worked.
  invalid,

  /// The scene needs a definition that is unavailable, so it can only be read.
  readOnly,

  /// What must be kept does not fit in the space allowed for a save.
  tooLarge,
}

/// A rejected operation. The scene is exactly as it was before the call.
final class SceneConflict implements Exception {
  const SceneConflict(this.message, {this.reason = ConflictReason.invalid});

  final String message;
  final ConflictReason reason;

  @override
  String toString() => message;
}

/// An observation that is unavailable, and why.
///
/// Definitions may return or throw one. [source] is the reading where the
/// trouble started and stays the same as the problem reaches dependents.
final class Problem implements Exception {
  const Problem(this.message, {this.source, this.cause});

  final String message;
  final Ref? source;

  /// The original error for diagnosis. It takes no part in equality or storage.
  final Object? cause;

  Problem from(Ref ref) =>
      source == null ? Problem(message, source: ref, cause: cause) : this;

  @override
  bool operator ==(Object other) =>
      other is Problem && other.message == message && other.source == source;

  @override
  int get hashCode => Object.hash(message, source);

  @override
  String toString() => message;
}

/// A live reference to the reading [name] of [part].
final class Ref {
  const Ref(this.part, this.name);

  final String part;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Ref && other.part == part && other.name == name;

  @override
  int get hashCode => Object.hash(part, name);

  @override
  String toString() => '$part.$name';
}

/// A number that only makes sense together with its unit.
final class Quantity {
  const Quantity(this.value, this.unit);

  final num value;
  final String unit;

  @override
  bool operator ==(Object other) =>
      other is Quantity && other.value == value && other.unit == unit;

  @override
  int get hashCode => Object.hash(value, unit);

  @override
  String toString() => '$value $unit';
}

/// One thing in the scene: the exact version of its definition, its editable
/// inputs and what it remembers.
///
/// Name the version in [kind], such as `pitch@1`. Inputs hold bool, String,
/// finite num, [Quantity], [Ref], and lists and string-keyed maps of those.
/// The constructor copies and freezes them, and throws [SceneConflict] for
/// anything else.
///
/// [memory] only sets the starting memory of a part that is new to the scene.
/// Editing an existing part of the same kind keeps its running memory.
final class Part {
  Part(
    this.kind,
    Map<String, Object?> inputs, {
    Map<String, Object?> memory = const {},
  }) : inputs = _data(inputs, 'inputs', refs: true),
       memory = _data(memory, 'memory', refs: false);

  Part._(this.kind, this.inputs, this.memory);

  final String kind;
  final Map<String, Object> inputs;
  final Map<String, Object> memory;

  /// This part with memory that is already frozen.
  Part remembering(Map<String, Object> memory) =>
      Part._(kind, inputs, Map.unmodifiable(memory));

  bool sameSettings(Part other) =>
      kind == other.kind && sameValue(inputs, other.inputs);

  @override
  bool operator ==(Object other) =>
      other is Part && sameSettings(other) && sameValue(memory, other.memory);

  @override
  int get hashCode => Object.hash(kind, _hash(inputs), _hash(memory));

  @override
  String toString() => 'Part($kind, $inputs)';
}

Map<String, Object> _data(
  Map<String, Object?> data,
  String what, {
  required bool refs,
}) {
  try {
    return freeze(data, refs: refs) as Map<String, Object>;
  } on Problem catch (problem) {
    throw SceneConflict('Unusable $what: ${problem.message}');
  }
}

const _maxNesting = 32;
const _maxValues = 100000;

/// Copies [value] into deeply unmodifiable scene data. Throws [Problem].
///
/// [refs] permits references, which belong in inputs and never in results.
Object freeze(Object? value, {required bool refs}) {
  var count = 0;
  Object copy(Object? value, int depth) {
    if (++count > _maxValues) throw const Problem('Too much data');
    if (depth > _maxNesting) throw const Problem('Data is nested too deeply');
    switch (value) {
      case bool() || String():
        return value!;
      case num():
        if (!value.isFinite) throw const Problem('A number must be finite');
        return value;
      case Quantity():
        if (!value.value.isFinite) {
          throw const Problem('A quantity must be finite');
        }
        return value;
      case Ref() when refs:
        return value;
      case List():
        return List<Object>.unmodifiable([
          for (final item in value) copy(item, depth + 1),
        ]);
      case Map():
        final result = <String, Object>{};
        for (final MapEntry(:key, value: item) in value.entries) {
          if (key is! String) throw const Problem('Map keys must be text');
          result[key] = copy(item, depth + 1);
        }
        return UnmodifiableMapView(result);
      default:
        throw Problem('${value.runtimeType} is not scene data');
    }
  }

  return copy(value, 0);
}

/// Every reference inside frozen data.
Iterable<Ref> refsIn(Object value) sync* {
  switch (value) {
    case Ref():
      yield value;
    case List():
      for (final item in value) {
        yield* refsIn(item as Object);
      }
    case Map():
      for (final item in value.values) {
        yield* refsIn(item as Object);
      }
  }
}

bool sameValue(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameValue(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.entries.every(
          (e) => b.containsKey(e.key) && sameValue(e.value, b[e.key]),
        );
  }
  return a == b;
}

int _hash(Object? value) => switch (value) {
  List() => Object.hashAll(value.map(_hash)),
  Map() => Object.hashAllUnordered(
    value.entries.map((e) => Object.hash(e.key, _hash(e.value))),
  ),
  _ => value.hashCode,
};

// Storage. Every JSON object carries one tag, so learner data that happens to
// have a key named "ref" can never be mistaken for a reference.

Object encodeValue(Object value) => switch (value) {
  Quantity() => {
    'quantity': [value.value, value.unit],
  },
  Ref() => {
    'ref': [value.part, value.name],
  },
  List() => [for (final item in value) encodeValue(item as Object)],
  Map() => {
    'map': {
      for (final e in value.entries) e.key: encodeValue(e.value as Object),
    },
  },
  _ => value,
};

/// Reverses [encodeValue]. Throws [FormatException] or [TypeError].
Object decodeValue(Object? json) {
  if (json is List) return [for (final item in json) decodeValue(item)];
  if (json is! Map) {
    return json ?? (throw const FormatException('Missing value'));
  }
  if (json.length != 1) throw const FormatException('Ambiguous value');
  final MapEntry(:key, :value) = json.entries.single;
  return switch ((key, value)) {
    ('quantity', [final num amount, final String unit]) => Quantity(
      amount,
      unit,
    ),
    ('ref', [final String part, final String name]) => Ref(part, name),
    ('map', final Map<String, dynamic> map) => {
      for (final e in map.entries) e.key: decodeValue(e.value),
    },
    _ => throw FormatException('Unknown value $key'),
  };
}

Object encodePart(Part part) => {
  'kind': part.kind,
  'inputs': encodeValue(part.inputs),
  'memory': encodeValue(part.memory),
};

Part decodePart(Object? json) {
  final data = json as Map<String, dynamic>;
  return Part(
    data['kind'] as String,
    decodeValue(data['inputs']) as Map<String, Object?>,
    memory: decodeValue(data['memory']) as Map<String, Object?>,
  );
}

Object encodeProblem(Problem problem) => {
  'message': problem.message,
  if (problem.source case final source?) 'source': [source.part, source.name],
};

Problem decodeProblem(Object? json) {
  final data = json as Map<String, dynamic>;
  return Problem(
    data['message'] as String,
    source: switch (data['source']) {
      null => null,
      [final String part, final String name] => Ref(part, name),
      _ => throw const FormatException('Unknown source'),
    },
  );
}
