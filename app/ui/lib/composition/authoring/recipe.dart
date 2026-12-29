/// New behavior described as data, for one lesson or the shared collection.
library;

import 'dart:convert';

import '../engine.dart';
import 'operations.dart';
import 'units.dart';

export 'units.dart' show RecipeRejected;

/// A measurement a recipe takes, and the values it was checked for.
typedef RecipeInput = ({String unit, Dimension dimension, Range range});

/// A named observation a recipe offers.
typedef RecipeOutput = ({String of, String unit, Range range});

/// A known result: with [given], [output] lies [within] this much of [expect].
typedef Check = ({
  Map<String, Quantity> given,
  String output,
  Quantity expect,
  num within,
});

typedef _Step = ({String name, String operation, Map<String, Object> takes});

/// A small calculation wired from [operations].
///
/// ```json
/// {
///   "name": "glide", "version": 1,
///   "inputs": {"reading": {"unit": "A", "min": 0, "max": 10}},
///   "steps": [{"name": "tone", "operation": "rescale", "takes": {
///     "of": "reading",
///     "fromLow": {"value": 0, "unit": "A"},
///     "fromHigh": {"value": 4, "unit": "A"},
///     "toLow": {"value": 220, "unit": "Hz"},
///     "toHigh": {"value": 660, "unit": "Hz"}}}],
///   "outputs": {"hz": {"of": "tone", "unit": "Hz"}},
///   "checks": [{"given": {"reading": {"value": 2, "unit": "A"}},
///     "output": "hz", "expect": {"value": 440, "unit": "Hz"}, "within": 0.01}]
/// }
/// ```
///
/// A step names inputs and earlier steps, so there is no way to write a loop.
/// An instance has consistent units, gives a finite answer everywhere within
/// its input ranges, passes its own checks and does at most [maxSteps] cheap
/// operations per output.
final class Recipe {
  Recipe._({
    required this.name,
    required this.version,
    required this.inputs,
    required this.outputs,
    required this.checks,
    required this.source,
    required this.behavior,
    required List<_Step> steps,
  }) : _steps = steps;

  static const maxCharacters = 16384;
  static const maxInputs = 6;
  static const maxSteps = 32;
  static const maxOutputs = 8;
  static const maxChecks = 32;

  /// Reads an untrusted description. Throws [RecipeRejected].
  factory Recipe.parse(String source) {
    if (source.length > maxCharacters) {
      reject('A recipe can be at most $maxCharacters characters');
    }
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (error) {
      reject('This is not valid JSON: ${error.message}');
    }
    return _read(json);
  }

  final String name;
  final int version;
  final Map<String, RecipeInput> inputs;
  final Map<String, RecipeOutput> outputs;
  final List<Check> checks;
  final List<_Step> _steps;

  /// The complete recipe in a fixed notation. Save this to keep its meaning.
  final String source;

  /// The part of [source] that determines results.
  final String behavior;

  /// The kind while it belongs to one lesson. It can never shadow a built-in
  /// or shared kind.
  String get localKind => 'local/$name@$version';

  /// The kind once it is published for everyone.
  String get sharedKind => 'shared/$name@$version';

  /// Evaluates this recipe wherever the scene is read, as [kind].
  ///
  /// Only for trusted fixtures, such as retained lessons under review and
  /// tests. A lesson uses a `Calculator`, which evaluates in an isolate.
  Definitions fixtureDefinitions(String kind) => {
    kind: {
      for (final output in outputs.keys)
        output: (read) => _observe(output, read),
    },
  };

  /// Computes [output] in the unit it declares. Throws [Problem] for a missing,
  /// mismatched or out of range input, but only if this output needs it.
  Quantity observe(String output, Map<String, Quantity> given) => _observe(
    output,
    (name) => given[name] ?? (throw Problem('"$name" is missing')),
  );

  /// Computes [output] in base units from [given] in base units.
  double compute(String output, double Function(String input) given) {
    final done = <String, double>{};
    double value(Object source) => switch (source) {
      final double constant => constant,
      final String name => done[name] ??= given(name),
      _ => throw StateError('Unknown source'),
    };
    final needed = _needed(outputs[output]!.of);
    for (final step in _steps) {
      if (!needed.contains(step.name)) continue;
      done[step.name] = operations[step.operation]!.apply({
        for (final e in step.takes.entries) e.key: value(e.value),
      });
    }
    return value(outputs[output]!.of);
  }

  /// Why [check] fails, or null if it holds.
  String? failure(Check check) {
    final output = outputs[check.output];
    if (output == null) return 'There is no output "${check.output}"';
    final expected = unitNamed(check.expect.unit);
    if (expected?.dimension != unitNamed(output.unit)!.dimension) {
      return '"${check.output}" is measured in ${output.unit}, '
          'not ${check.expect.unit}';
    }
    if (!check.expect.value.isFinite ||
        !check.within.isFinite ||
        check.within < 0) {
      return 'A check needs a finite result and margin';
    }
    try {
      final got = observe(check.output, check.given);
      final value = got.value * unitNamed(got.unit)!.factor / expected!.factor;
      if ((value - check.expect.value).abs() <= check.within) return null;
      return '"${check.output}" should be ${check.expect} '
          'but is $value ${check.expect.unit}';
    } on Problem catch (problem) {
      return problem.message;
    }
  }

  /// The value of input [name] in base units, given as [value]. Throws
  /// [Problem] if this recipe was not made for it.
  double fit(String name, Object value) {
    final input = inputs[name]!;
    final unit = value is Quantity ? unitNamed(value.unit) : null;
    if (value is! Quantity || unit?.dimension != input.dimension) {
      throw Problem('"$name" needs a measurement in ${input.unit}');
    }
    final base = value.value * unit!.factor;
    if (!_within(input.range, base, 1e-12)) {
      final factor = unitNamed(input.unit)!.factor;
      throw Problem(
        '"$name" is outside the range this works for, '
        '${input.range.low / factor} to ${input.range.high / factor} '
        '${input.unit}',
      );
    }
    return base.clamp(input.range.low, input.range.high);
  }

  /// The inputs that [output] depends on.
  Iterable<String> inputsOf(String output) =>
      _needed(outputs[output]!.of).where(inputs.containsKey);

  /// Whether [results] could have come from this recipe: every output, in its
  /// own unit and within the range that was worked out beforehand.
  bool offers(Map<String, Quantity> results) =>
      results.length == outputs.length &&
      outputs.entries.every((e) {
        final result = results[e.key];
        final (of: _, :unit, :range) = e.value;
        return result != null &&
            result.unit == unit &&
            _within(range, result.value * unitNamed(unit)!.factor, 1e-9);
      });

  Quantity _observe(String output, Read read) {
    final declared = outputs[output];
    if (declared == null) throw Problem('There is no output "$output"');
    final value = compute(output, (name) => fit(name, read(name)));
    return Quantity(value / unitNamed(declared.unit)!.factor, declared.unit);
  }

  Set<String> _needed(String last) {
    final needed = {last};
    for (final step in _steps.reversed) {
      if (needed.contains(step.name)) {
        needed.addAll(step.takes.values.whereType<String>());
      }
    }
    return needed;
  }
}

/// Allows for the [rounding] of a conversion. False for NaN.
bool _within(Range range, num value, double rounding) {
  final slack = rounding * _size(range);
  return value >= range.low - slack && value <= range.high + slack;
}

double _size(Range range) =>
    range.low.abs() > range.high.abs() ? range.low.abs() : range.high.abs();

// Reading the description. Everything unknown is refused rather than ignored,
// so an author finds out that a wish had no effect.

final _name = RegExp(r'^[a-z][a-zA-Z0-9]{0,31}$');

Recipe _read(Object? json) {
  final data = _object(
    json,
    'A recipe',
    const {'name', 'version', 'inputs', 'steps', 'outputs'},
    optional: const {'checks'},
  );
  final name = _named(data['name'], 'A recipe');
  final version = data['version'];
  if (version is! int || version < 1 || version > 9999) {
    reject('"version" must be a whole number from 1 to 9999');
  }

  final known = <String, ({Dimension dimension, Range range})>{};
  final inputs = <String, RecipeInput>{};
  for (final e in _entries(data['inputs'], 'inputs', Recipe.maxInputs)) {
    final where = 'Input "${e.key}"';
    final input = _object(e.value, where, const {'unit', 'min', 'max'});
    final unit = _unit(input['unit'], where);
    final range = (
      low: _number(input['min'], where) * unit.factor,
      high: _number(input['max'], where) * unit.factor,
    );
    if (!range.low.isFinite || !range.high.isFinite || range.low > range.high) {
      reject('$where needs "min" at or below "max"');
    }
    inputs[e.key] = (
      unit: input['unit'] as String,
      dimension: unit.dimension,
      range: range,
    );
    known[e.key] = (dimension: unit.dimension, range: range);
  }

  final steps = <_Step>[];
  for (final json in _list(data['steps'], 'steps', Recipe.maxSteps)) {
    final step = _object(json, 'A step', const {'name', 'operation', 'takes'});
    final name = _named(step['name'], 'A step');
    final where = 'Step "$name"';
    if (known.containsKey(name)) reject('$where uses a name that is taken');
    final operation = operations[step['operation']];
    if (operation == null) {
      reject(
        '$where asks for an unknown operation. '
        'Available: ${operations.keys.join(', ')}',
      );
    }
    final takes = <String, Object>{};
    final dimensions = <String, Dimension>{};
    final ranges = <String, Range>{};
    final given = _object(step['takes'], where, operation.takes);
    for (final argument in operation.takes) {
      final source = given[argument];
      if (source is String) {
        final from = known[source];
        if (from == null) {
          reject('$where takes "$source", which is no input or earlier step');
        }
        takes[argument] = source;
        dimensions[argument] = from.dimension;
        ranges[argument] = from.range;
      } else {
        final constant = _quantity(source, '$where, "$argument"');
        final unit = unitNamed(constant.unit)!;
        final value = constant.value * unit.factor;
        takes[argument] = value.toDouble();
        dimensions[argument] = unit.dimension;
        ranges[argument] = (low: value.toDouble(), high: value.toDouble());
      }
    }
    final Dimension dimension;
    final Range range;
    try {
      dimension = operation.dimension(dimensions);
      range = operation.range(ranges);
    } on RecipeRejected catch (error) {
      reject('$where: ${error.message}');
    }
    if (!range.low.isFinite || !range.high.isFinite) {
      reject('$where can grow beyond what can be calculated');
    }
    known[name] = (dimension: dimension, range: range);
    steps.add((
      name: name,
      operation: step['operation'] as String,
      takes: Map.unmodifiable(takes),
    ));
  }

  final outputs = <String, RecipeOutput>{};
  for (final e in _entries(data['outputs'], 'outputs', Recipe.maxOutputs)) {
    final where = 'Output "${e.key}"';
    if (inputs.containsKey(e.key)) reject('$where is also an input');
    final output = _object(e.value, where, const {'of', 'unit'});
    final of = output['of'];
    final from = known[of];
    if (of is! String || from == null) {
      reject('$where refers to "$of", which is no input or step');
    }
    final unit = _unit(output['unit'], where);
    if (unit.dimension != from.dimension) {
      reject('$where is not something measured in ${output['unit']}');
    }
    if (!(from.range.low / unit.factor).isFinite ||
        !(from.range.high / unit.factor).isFinite) {
      reject('$where can grow beyond what can be calculated');
    }
    outputs[e.key] = (
      of: of,
      unit: output['unit'] as String,
      range: from.range,
    );
  }
  if (outputs.isEmpty) reject('A recipe needs an output');

  final checks = <Check>[
    for (final json in _list(
      data['checks'] ?? const [],
      'checks',
      Recipe.maxChecks,
    ))
      _check(json),
  ];

  final behavior = {
    'inputs': data['inputs'],
    'steps': data['steps'],
    'outputs': data['outputs'],
  };
  final recipe = Recipe._(
    name: name,
    version: version,
    inputs: Map.unmodifiable(inputs),
    outputs: Map.unmodifiable(outputs),
    checks: List.unmodifiable(checks),
    steps: List.unmodifiable(steps),
    source: jsonEncode(
      _sorted({
        ...behavior,
        'name': name,
        'version': version,
        'checks': data['checks'] ?? const [],
      }),
    ),
    behavior: jsonEncode(_sorted(behavior)),
  );
  for (final (i, check) in checks.indexed) {
    final failure = recipe.failure(check);
    if (failure != null) reject('Check ${i + 1}: $failure');
  }
  return recipe;
}

Check _check(Object? json) {
  const where = 'A check';
  final check = _object(json, where, const {
    'given',
    'output',
    'expect',
    'within',
  });
  final output = check['output'];
  if (output is! String) reject('$where needs the name of an output');
  return (
    given: Map.unmodifiable({
      for (final e in _entries(check['given'], 'given', Recipe.maxInputs))
        e.key: _quantity(e.value, where),
    }),
    output: output,
    expect: _quantity(check['expect'], where),
    within: _number(check['within'], where),
  );
}

Map<String, Object?> _object(
  Object? json,
  String where,
  Set<String> keys, {
  Set<String> optional = const {},
}) {
  if (json is! Map<String, Object?>) {
    reject('$where must be an object with ${keys.join(', ')}');
  }
  for (final key in keys) {
    if (!json.containsKey(key)) reject('$where is missing "$key"');
  }
  for (final key in json.keys) {
    if (!keys.contains(key) && !optional.contains(key)) {
      reject('$where has an unknown "${_short(key)}"');
    }
  }
  return json;
}

Iterable<MapEntry<String, Object?>> _entries(
  Object? json,
  String what,
  int most,
) {
  if (json is! Map<String, Object?>) reject('"$what" must be an object');
  if (json.length > most) reject('There can be at most $most $what');
  for (final key in json.keys) {
    _named(key, 'An entry in "$what"');
  }
  return json.entries;
}

List<Object?> _list(Object? json, String what, int most) {
  if (json is! List) reject('"$what" must be a list');
  if (json.length > most) reject('There can be at most $most $what');
  return json;
}

String _named(Object? json, String where) {
  if (json is! String || !_name.hasMatch(json)) {
    reject(
      '$where needs a name of up to 32 letters and digits that starts with a '
      'small letter',
    );
  }
  return json;
}

double _number(Object? json, String where) {
  if (json is! num || !json.isFinite) reject('$where needs a finite number');
  return json.toDouble();
}

Unit _unit(Object? json, String where) {
  final unit = json is String ? unitNamed(json) : null;
  return unit ?? reject('$where has an unknown unit "${_short('$json')}"');
}

Quantity _quantity(Object? json, String where) {
  final data = _object(json, where, const {'value', 'unit'});
  _unit(data['unit'], where);
  return Quantity(_number(data['value'], where), data['unit'] as String);
}

String _short(String text) =>
    text.length <= 40 ? text : '${text.substring(0, 40)}…';

Object? _sorted(Object? json) => switch (json) {
  Map<String, Object?>() => {
    for (final key in json.keys.toList()..sort()) key: _sorted(json[key]),
  },
  List() => [for (final item in json) _sorted(item)],
  _ => json,
};
