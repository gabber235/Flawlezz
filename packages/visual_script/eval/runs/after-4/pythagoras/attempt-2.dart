import 'dart:math';
import 'package:visual/visual.dart';

const double b = 4;

Visual visual() => Visual(
  title: 'Pythagorean theorem',
  steps: ['Triangle', 'Leg squares', 'Hypotenuse square', 'Compare'],
  inputs: [Input('a', 'Leg a', 3, min: 1, max: 6, unit: 'units')],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('a');
  final c = sqrt(a * a + b * b);
  final s = f.step;
  final captions = [
    'A right triangle with legs a and b, and hypotenuse c.',
    'Squares on the legs have areas a² and b².',
    'The square on the hypotenuse has area c².',
    'a² + b² = c², so the two smaller areas add up to the largest.',
  ];

  final c0 = P(0, 0);
  final pa = P(a, 0);
  final pb = P(0, b);

  return Scene(
    caption: captions[s],
    parts: [
      Chart(
        x: Axis('x', -5, 12),
        y: Axis('y', -6, 12),
        lines: <Line>[
          Line('legA', <P>[c0, pa], label: 'a', tone: 'main'),
          Line('legB', <P>[c0, pb], label: 'b', tone: 'main'),
          Line('hyp', <P>[pa, pb], label: 'c', tone: 'main'),
          if (s >= 1)
            Line('sqA', <P>[c0, pa, P(a, -a), P(0, -a)],
                label: 'a²', tone: 'accent', fill: true),
          if (s >= 1)
            Line('sqB', <P>[c0, pb, P(-b, b), P(-b, 0)],
                label: 'b²', tone: 'accent', fill: true),
          if (s >= 2)
            Line('sqC', <P>[pa, pb, P(b, b + a), P(a + b, a)],
                label: 'c²', tone: s == 3 ? 'good' : 'accent', fill: true),
        ],
        dots: <Dot>[
          Dot('C', c0, label: 'C'),
          Dot('A', pa, label: 'A', tone: 'accent', grab: 'a'),
          Dot('B', pb, label: 'B'),
        ],
      ),
    ],
    values: <Value>[
      if (s <= 1) Value('Leg a', a, unit: 'units'),
      if (s <= 1) Value('Leg b', b, unit: 'units'),
      if (s >= 1) Value('a²', a * a),
      if (s >= 1) Value('b²', b * b),
      if (s >= 2) Value('c²', c * c),
      if (s >= 3) Value('a² + b²', a * a + b * b),
    ],
  );
}