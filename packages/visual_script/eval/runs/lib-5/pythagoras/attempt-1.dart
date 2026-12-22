import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: [
    'The right triangle',
    'Squares on the legs',
    'Square on the hypotenuse',
    'Compare the areas',
  ],
  inputs: [Input('a', 'Leg a', 4, min: 1, max: 5)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('a');
  const b = 3.0;
  final c = sqrt(a * a + b * b);
  final legsOn = f.step >= 1;
  final hypOn = f.step >= 2;
  final done = f.step == 3;

  String legTone() => done ? 'good' : (f.step == 1 ? 'accent' : 'muted');
  String hypTone() => done ? 'good' : (f.step == 2 ? 'accent' : 'muted');

  final lines = <Line>[
    Line('tri', [P(0, 0), P(a, 0), P(0, b)],
        label: 'Triangle', tone: 'main', fill: true),
    if (legsOn) ...[
      Line('sq_a', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)],
          label: 'a²', tone: legTone(), fill: true),
      Line('sq_b', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)],
          label: 'b²', tone: legTone(), fill: true),
    ],
    if (hypOn)
      Line('sq_c', [P(a, 0), P(0, b), P(b, b + a), P(a + b, a)],
          label: 'c²', tone: hypTone(), fill: true),
  ];

  final captions = [
    'A right triangle has legs a and b and hypotenuse c.',
    'The squares on the legs have areas a² and b².',
    'The square on the hypotenuse has area c².',
    'The two smaller squares together match the largest square: a² + b² = c².',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('x', -4, 9),
        y: Axis('y', -6, 9),
        lines: lines,
      ),
    ],
    values: [
      Value('a²', double.parse((a * a).toStringAsFixed(2))),
      if (legsOn) Value('b²', b * b),
      if (f.step >= 3) Value('a² + b²', double.parse((a * a + b * b).toStringAsFixed(2))),
      if (hypOn) Value('c²', double.parse((c * c).toStringAsFixed(2))),
    ],
  );
}