import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['Right triangle', 'Squares on the legs', 'Square on the hypotenuse', 'Compare the areas'],
  inputs: [Input('a', 'Leg a', 3, min: 1, max: 6)],
  look: 'studio',
);

double r2(double x) => (x * 100).round() / 100;

Scene frame(Frame f) {
  final a = f.number('a');
  const b = 4.0;
  final c = sqrt(a * a + b * b);
  final s = f.step;
  final sq = s == 3 ? 'good' : 'accent';
  return Scene(
    caption: [
      'A right triangle has legs a and b, and a hypotenuse c.',
      'A square is drawn on each leg, with area a² and b².',
      'A square on the hypotenuse has area c².',
      'The two leg areas add up to the hypotenuse area. Drag B to change a.',
    ][s],
    parts: [
      Chart(
        x: Axis('x', -5, 11),
        y: Axis('y', -7, 11),
        lines: [
          Line('tri', [P(0, 0), P(a, 0), P(0, b), P(0, 0)], label: 'Triangle', tone: 'main'),
          if (s >= 1)
            Line('sqA', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)], label: 'a²', tone: sq, fill: true),
          if (s >= 1)
            Line('sqB', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)], label: 'b²', tone: sq, fill: true),
          if (s >= 2)
            Line('sqC', [P(a, 0), P(a + b, a), P(b, a + b), P(0, b)], label: 'c²', tone: sq, fill: true),
        ],
        dots: [
          Dot('A', P(0, 0), label: 'A', tone: 'main'),
          Dot('B', P(a, 0), label: 'B', tone: 'accent', grab: 'a'),
          Dot('C', P(0, b), label: 'C', tone: 'main'),
        ],
      ),
    ],
    values: [
      Value('a²', r2(a * a)),
      Value('b²', r2(b * b)),
      Value('c²', r2(c * c)),
      Value('a² + b²', r2(a * a + b * b)),
    ],
  );
}