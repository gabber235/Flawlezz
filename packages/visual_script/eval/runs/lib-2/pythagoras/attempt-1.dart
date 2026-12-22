import 'package:visual/visual.dart';
import 'dart:math';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['A right triangle', 'Squares on the legs', 'Square on the hypotenuse', 'The areas add up'],
  inputs: [Input('a', 'Leg a', 3, min: 1, max: 6)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('a');
  const b = 4.0;
  final c = sqrt(a * a + b * b);
  String tone(int i) => f.step == 3 ? 'good' : (f.step == i ? 'accent' : 'other');
  Line sq(String id, List<P> pts, String t) => Line(id, pts, label: '', tone: t, fill: true);
  return Scene(
    caption: [
      'A right triangle has legs a and b and a hypotenuse c.',
      'Each leg has a square built on it. Its area is the leg squared.',
      'The hypotenuse has a square too. Its area is c squared.',
      'The two leg squares add up to the hypotenuse square: a² + b² = c².',
    ][f.step],
    parts: [
      Chart(
        x: Axis('x', -6, 12),
        y: Axis('y', -7, 12),
        lines: [
          Line('tri', [P(0, 0), P(a, 0), P(0, b)], label: '', tone: 'main', fill: true),
          if (f.step >= 1) sq('sa', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)], tone(1)),
          if (f.step >= 1) sq('sb', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)], tone(1)),
          if (f.step >= 2) sq('sc', [P(a, 0), P(0, b), P(b, a + b), P(a + b, a)], tone(2)),
        ],
        dots: [Dot('B', P(a, 0), label: 'Drag leg a', tone: 'accent', grab: 'a')],
      ),
    ],
    values: [
      Value('a²', a * a),
      Value('b²', b * b),
      Value('c²', c * c),
      if (f.step == 3) Value('a² + b²', a * a + b * b),
    ],
  );
}