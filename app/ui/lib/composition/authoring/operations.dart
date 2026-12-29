/// The approved operations a recipe can wire together.
///
/// Every operation is pure, takes a fixed set of arguments and does a small,
/// constant amount of work. None can loop, build text or collections, or reach
/// a device. Adding one is a reviewed app change. A saved recipe relies on
/// what an operation means, so changed behavior needs a new operation name.
library;

import 'dart:math' as math;

import 'units.dart';

/// Every value an argument can take, in base units.
typedef Range = ({double low, double high});

final class Operation {
  const Operation._(this.takes, this.dimension, this.range, this.apply);

  final Set<String> takes;

  /// The dimension of the result. Throws [RecipeRejected] for a mismatch.
  final Dimension Function(Map<String, Dimension> of) dimension;

  /// Encloses every result for arguments within these ranges. Throws
  /// [RecipeRejected] if some of them would have no answer.
  final Range Function(Map<String, Range> of) range;

  final double Function(Map<String, double> of) apply;
}

final Map<String, Operation> operations = Map.unmodifiable({
  'add': Operation._(
    const {'a', 'b'},
    _alike,
    (r) => (low: r['a']!.low + r['b']!.low, high: r['a']!.high + r['b']!.high),
    (v) => v['a']! + v['b']!,
  ),
  'subtract': Operation._(
    const {'a', 'b'},
    _alike,
    (r) => (low: r['a']!.low - r['b']!.high, high: r['a']!.high - r['b']!.low),
    (v) => v['a']! - v['b']!,
  ),
  'multiply': Operation._(
    const {'a', 'b'},
    (d) => times(d['a']!, d['b']!),
    (r) => _corners(r['a']!, r['b']!, (a, b) => a * b),
    (v) => v['a']! * v['b']!,
  ),
  'divide': Operation._(const {'a', 'b'}, (d) => per(d['a']!, d['b']!), (r) {
    final b = r['b']!;
    if (b.low <= 0 && b.high >= 0) reject('"b" can be zero');
    return _corners(r['a']!, b, (a, b) => a / b);
  }, (v) => v['a']! / v['b']!),
  'squareRoot': Operation._(
    const {'of'},
    (d) => rootOf(d['of']!) ?? reject('"of" has no unit for its square root'),
    (r) {
      final of = r['of']!;
      if (of.low < 0) reject('"of" can be negative');
      return (low: math.sqrt(of.low), high: math.sqrt(of.high));
    },
    (v) => math.sqrt(v['of']!),
  ),
  // Maps one scale onto another and holds still beyond both ends.
  'rescale': Operation._(
    const {'of', 'fromLow', 'fromHigh', 'toLow', 'toHigh'},
    (d) {
      if (d['of'] != d['fromLow'] || d['of'] != d['fromHigh']) {
        reject('"of", "fromLow" and "fromHigh" measure different things');
      }
      if (d['toLow'] != d['toHigh']) {
        reject('"toLow" and "toHigh" measure different things');
      }
      return d['toLow']!;
    },
    (r) {
      if (r['fromHigh']!.low <= r['fromLow']!.high) {
        reject('"fromHigh" must always be above "fromLow"');
      }
      final (a, b) = (r['toLow']!, r['toHigh']!);
      return (low: math.min(a.low, b.low), high: math.max(a.high, b.high));
    },
    (v) {
      final low = v['fromLow']!;
      final part = ((v['of']! - low) / (v['fromHigh']! - low)).clamp(0.0, 1.0);
      return v['toLow']! * (1 - part) + v['toHigh']! * part;
    },
  ),
  'pendulumAngle': Operation._(_pendulum, (d) => _pendulumTakes(d, angle), (r) {
    _pendulumAllows(r);
    return _around(_widest(r['release']!));
  }, (v) => _swing(v).angle),
  // The speed of the bob along its arc. Its sign gives the direction.
  'pendulumSpeed': Operation._(_pendulum, (d) => _pendulumTakes(d, speed), (r) {
    _pendulumAllows(r);
    return _around(
      2 *
          math.sin(_widest(r['release']!) / 2) *
          math.sqrt(r['gravity']!.high * r['length']!.high),
    );
  }, (v) => _swing(v).speed),
});

Dimension _alike(Map<String, Dimension> d) =>
    d['a'] == d['b'] ? d['a']! : reject('"a" and "b" measure different things');

Range _corners(Range a, Range b, double Function(double, double) f) {
  final results = [
    f(a.low, b.low),
    f(a.low, b.high),
    f(a.high, b.low),
    f(a.high, b.high),
  ];
  return (low: results.reduce(math.min), high: results.reduce(math.max));
}

double _widest(Range r) => math.max(r.low.abs(), r.high.abs());

Range _around(double most) => (low: -most, high: most);

const _pendulum = {'length', 'release', 'gravity', 'time'};

Dimension _pendulumTakes(Map<String, Dimension> d, Dimension result) {
  final needs = {
    'length': length,
    'release': angle,
    'gravity': acceleration,
    'time': duration,
  };
  for (final MapEntry(:key, :value) in needs.entries) {
    if (d[key] != value) reject('"$key" measures something else');
  }
  return result;
}

/// Close to upright the period grows without bound and rounding decides which
/// way the bob falls, so the model stops at 175 degrees.
const _steepest = 175 * math.pi / 180;

/// Beyond this many radians of small swings, rounding shows in the result.
const _longest = 1e7;

void _pendulumAllows(Map<String, Range> r) {
  if (r['length']!.low <= 0) reject('"length" must stay above zero');
  if (r['gravity']!.low <= 0) reject('"gravity" must stay above zero');
  if (r['time']!.low < 0) reject('"time" cannot be negative');
  if (_widest(r['release']!) > _steepest * (1 + 1e-12)) {
    reject('"release" must stay within 175 degrees of hanging still');
  }
  final rate = math.sqrt(r['gravity']!.high / r['length']!.low);
  if (!(rate * r['time']!.high <= _longest)) {
    reject('"time" covers more swings than can be followed accurately');
  }
}

/// A rigid pendulum without friction, let go from rest at time zero.
///
/// This is the exact solution in Jacobi elliptic functions, found through the
/// arithmetic-geometric mean. Unlike a stepped integration it costs the same
/// at any time and cannot gain energy over a long run.
({double angle, double speed}) _swing(Map<String, double> v) {
  final release = v['release']!;
  if (release == 0) return (angle: 0, speed: 0);
  final rate = math.sqrt(v['gravity']! / v['length']!);
  final k = math.sin(release.abs() / 2);
  final complement = math.cos(release / 2);

  final means = [1.0];
  final gaps = [k];
  var other = complement;
  while (gaps.last > 1e-16 && means.length < 12) {
    final mean = means.last;
    means.add((mean + other) / 2);
    gaps.add((mean - other) / 2);
    other = math.sqrt(mean * other);
  }

  // A full swing lasts four quarter periods of pi / (2 * mean).
  final swing = 2 * math.pi / means.last;
  final steps = means.length - 1;
  var phase = math.pow(2, steps) * means.last * ((rate * v['time']!) % swing);
  for (var i = steps; i > 0; i--) {
    phase = (phase + math.asin(gaps[i] / means[i] * math.sin(phase))) / 2;
  }

  final sn = math.sin(phase);
  final dn = math.sqrt(1 - k * k * sn * sn);
  final side = release.sign;
  return (
    angle: side * 2 * math.asin(k * math.cos(phase) / dn),
    speed: -side * 2 * k * rate * complement * sn / dn * v['length']!,
  );
}
