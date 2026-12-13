import 'dart:math';
import 'package:visual/visual.dart';

const double bCoef = -4;
const double cCoef = 3;

Visual visual() => Visual(
  title: 'Parabola y = ax² + bx + c',
  steps: ['The curve', 'The vertex', 'Where it crosses'],
  inputs: [Input('a', 'Coefficient a', 1, min: 0.5, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('a');
  double y(double x) => a * x * x + bCoef * x + cCoef;

  final pts = <P>[
    for (var i = 0; i <= 40; i++) P(-1 + i * 0.25, y(-1 + i * 0.25)),
  ];

  final vx = -bCoef / (2 * a);
  final vy = y(vx);
  final disc = bCoef * bCoef - 4 * a * cCoef;
  final hasRoots = disc >= 0;
  final r1 = hasRoots ? (-bCoef - sqrt(disc)) / (2 * a) : 0.0;
  final r2 = hasRoots ? (-bCoef + sqrt(disc)) / (2 * a) : 0.0;

  final dots = <Dot>[];
  if (f.step >= 1) {
    dots.add(Dot('v', P(vx, vy), label: 'Vertex', tone: 'accent'));
  }
  if (f.step >= 2 && hasRoots) {
    dots.add(Dot('r1', P(r1, 0), label: 'Root', tone: 'good'));
    dots.add(Dot('r2', P(r2, 0), label: 'Root', tone: 'good'));
  }

  final caption = [
    'Changing a stretches the curve: a larger a makes it narrower.',
    'The vertex is the lowest point, at x = -b / 2a.',
    hasRoots
        ? 'The curve crosses the x axis where y = 0.'
        : 'With no real roots, the curve misses the x axis.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -1, 9),
        y: Axis('y', -6, 12),
        lines: [Line('curve', pts, label: 'y = ax² + bx + c', tone: 'main')],
        dots: dots,
      ),
    ],
    values: [
      Value('a', a),
      if (f.step >= 1)
        Value('Vertex', '(${vx.toStringAsFixed(1)}, ${vy.toStringAsFixed(1)})'),
      if (f.step >= 2) Value('Roots', hasRoots ? 'two' : 'none'),
    ],
  );
}