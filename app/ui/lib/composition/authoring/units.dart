/// The units a recipe may use, and what combining them means.
library;

import 'dart:math' as math;

/// Why a recipe cannot be used. The message is written for its author.
final class RecipeRejected implements Exception {
  const RecipeRejected(this.message);

  final String message;

  @override
  String toString() => message;
}

Never reject(String message) => throw RecipeRejected(message);

/// Powers of the base units. An angle and a count have their own, so rad/s
/// never passes for Hz and a queue length never passes for a plain number.
typedef Dimension = ({
  int metre,
  int kilogram,
  int second,
  int ampere,
  int kelvin,
  int radian,
  int item,
});

typedef Unit = ({double factor, Dimension dimension});

Dimension _dimension({
  int metre = 0,
  int kilogram = 0,
  int second = 0,
  int ampere = 0,
  int kelvin = 0,
  int radian = 0,
  int item = 0,
}) => (
  metre: metre,
  kilogram: kilogram,
  second: second,
  ampere: ampere,
  kelvin: kelvin,
  radian: radian,
  item: item,
);

final plain = _dimension();
final length = _dimension(metre: 1);
final duration = _dimension(second: 1);
final angle = _dimension(radian: 1);
final speed = _dimension(metre: 1, second: -1);
final acceleration = _dimension(metre: 1, second: -2);

final _current = _dimension(ampere: 1);
final _mass = _dimension(kilogram: 1);
final _power = _dimension(metre: 2, kilogram: 1, second: -3);

/// Units with an offset, such as °C, are left out because they do not scale.
final Map<String, Unit> _units = {
  '1': (factor: 1, dimension: plain),
  '%': (factor: 0.01, dimension: plain),
  'mm': (factor: 0.001, dimension: length),
  'cm': (factor: 0.01, dimension: length),
  'm': (factor: 1, dimension: length),
  'km': (factor: 1000, dimension: length),
  'ms': (factor: 0.001, dimension: duration),
  's': (factor: 1, dimension: duration),
  'min': (factor: 60, dimension: duration),
  'h': (factor: 3600, dimension: duration),
  'g': (factor: 0.001, dimension: _mass),
  'kg': (factor: 1, dimension: _mass),
  'mA': (factor: 0.001, dimension: _current),
  'A': (factor: 1, dimension: _current),
  'K': (factor: 1, dimension: _dimension(kelvin: 1)),
  'rad': (factor: 1, dimension: angle),
  'deg': (factor: math.pi / 180, dimension: angle),
  'items': (factor: 1, dimension: _dimension(item: 1)),
  'items/s': (factor: 1, dimension: _dimension(item: 1, second: -1)),
  'rad/s': (factor: 1, dimension: _dimension(radian: 1, second: -1)),
  'Hz': (factor: 1, dimension: _dimension(second: -1)),
  'm/s': (factor: 1, dimension: speed),
  'km/h': (factor: 1 / 3.6, dimension: speed),
  'm/s2': (factor: 1, dimension: acceleration),
  'N': (factor: 1, dimension: _dimension(metre: 1, kilogram: 1, second: -2)),
  'J': (factor: 1, dimension: _dimension(metre: 2, kilogram: 1, second: -2)),
  'W': (factor: 1, dimension: _power),
  'Pa': (factor: 1, dimension: _dimension(metre: -1, kilogram: 1, second: -2)),
  'V': (
    factor: 1,
    dimension: _dimension(metre: 2, kilogram: 1, second: -3, ampere: -1),
  ),
  'ohm': (
    factor: 1,
    dimension: _dimension(metre: 2, kilogram: 1, second: -3, ampere: -2),
  ),
};

/// Null for a unit recipes cannot reason about.
Unit? unitNamed(String name) => _units[name];

Dimension times(Dimension a, Dimension b) => _combine(a, b, (a, b) => a + b);

Dimension per(Dimension a, Dimension b) => _combine(a, b, (a, b) => a - b);

/// Null when a base unit would get a fractional power.
Dimension? rootOf(Dimension d) {
  final powers = [
    d.metre,
    d.kilogram,
    d.second,
    d.ampere,
    d.kelvin,
    d.radian,
    d.item,
  ];
  if (powers.any((power) => power.isOdd)) return null;
  return _combine(d, d, (power, _) => power ~/ 2);
}

Dimension _combine(Dimension a, Dimension b, int Function(int, int) f) => (
  metre: f(a.metre, b.metre),
  kilogram: f(a.kilogram, b.kilogram),
  second: f(a.second, b.second),
  ampere: f(a.ampere, b.ampere),
  kelvin: f(a.kelvin, b.kelvin),
  radian: f(a.radian, b.radian),
  item: f(a.item, b.item),
);
