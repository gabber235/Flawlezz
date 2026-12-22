import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['The triangle', 'Squares on the legs', 'Square on the hypotenuse'],
  inputs: [Input('leg', 'Leg a', 3, min: 1, max: 5, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('leg');
  const b = 4.0;
  final c = sqrt(a * a + b * b);

  final caption = [
    'A right triangle has legs a and b and hypotenuse c.',
    'The squares on the two legs have areas a² and b².',
    'The square on the hypotenuse has area c², which equals a² + b².',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -6, 10),
        y: Axis('y', -6, 10),
        lines: [
          Line('tri', <P>[P(0, 0), P(a, 0), P(0, b), P(0, 0)],
              label: 'Triangle', tone: 'main'),
          if (f.step >= 1)
            Line('sqa', <P>[P(0, 0), P(a, 0), P(a, -a), P(0, -a)],
                label: 'a²', tone: 'accent', fill: true),
          if (f.step >= 1)
            Line('sqb', <P>[P(0, 0), P(0, b), P(-b, b), P(-b, 0)],
                label: 'b²', tone: 'accent', fill: true),
          if (f.step >= 2)
            Line('sqc', <P>[P(a, 0), P(0, b), P(b, b + a), P(a + b, a)],
                label: 'c²', tone: 'good', fill: true),
        ],
      ),
    ],
    values: [
      Value('a²', a * a),
      Value('b²', b * b),
      if (f.step >= 2) Value('c²', c * c),
      if (f.step >= 2) Value('a² + b²', a * a + b * b),
    ],
  );
}