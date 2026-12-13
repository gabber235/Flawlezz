import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: [
    'Right triangle',
    'Square on the upright',
    'Square on the base',
    'Square on the hypotenuse',
  ],
  inputs: [Input('a', 'Base leg', 3, min: 1, max: 8, unit: 'units')],
  look: 'studio',
);

Scene frame(Frame f) {
  const b = 4.0;
  final a = f.number('a');
  final c = sqrt(a * a + b * b);
  final caption = [
    'A right triangle with legs a and b and hypotenuse c.',
    'The square on the upright leg has area b².',
    'The square on the base leg has area a².',
    'The square on the hypotenuse has area c², which equals a² + b².',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -6, 14),
        y: Axis('y', -9, 13),
        lines: [
          Line('tri', [P(0, 0), P(a, 0), P(0, b), P(0, 0)],
              label: 'Triangle', tone: 'main'),
          if (f.step >= 1)
            Line('sqB', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)],
                label: 'b²',
                tone: f.step == 1 ? 'accent' : 'good',
                fill: true),
          if (f.step >= 2)
            Line('sqA', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)],
                label: 'a²',
                tone: f.step == 2 ? 'accent' : 'good',
                fill: true),
          if (f.step == 3)
            Line('sqC', [P(0, b), P(a, 0), P(a + b, a), P(b, a + b), P(0, b)],
                label: 'c²', tone: 'accent', fill: true),
        ],
        dots: [
          Dot('base', P(a, 0), label: 'Base end', tone: 'accent', grab: 'a'),
        ],
      ),
    ],
    values: [
      if (f.step >= 1) Value('b²', b * b),
      if (f.step >= 2) Value('a²', a * a),
      if (f.step == 3) Value('c²', c * c),
      if (f.step == 3) Value('a² + b²', a * a + b * b),
    ],
  );
}