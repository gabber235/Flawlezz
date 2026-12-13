import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: [
    'The right triangle',
    'Squares on the legs',
    'Square on the hypotenuse',
    'Compare the areas',
  ],
  inputs: [Input('legA', 'Leg a', 4, min: 1, max: 6)],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.number('legA');
  const b = 3.0;
  final c = sqrt(a * a + b * b);
  final s = f.step;

  final captions = [
    'A right triangle has legs a and b, and the hypotenuse c opposite the right angle.',
    'Build a square on each leg. Their areas are a² and b².',
    'Build a square on the hypotenuse. Its area is c².',
    'The areas of the squares on a and b add up to the area of the square on c.',
  ];

  final legTone = s == 2 ? 'main' : 'accent';
  final hypTone = s == 2 ? 'accent' : (s == 3 ? 'good' : 'main');

  return Scene(
    caption: captions[s],
    parts: [
      Chart(
        x: Axis('x', -7, 11),
        y: Axis('y', -5, 11),
        lines: <Line>[
          Line('tri', <P>[P(0, 0), P(b, 0), P(0, a)],
              label: 'Triangle', tone: 'main', fill: true),
          if (s >= 1)
            Line('sa', <P>[P(0, 0), P(0, a), P(-a, a), P(-a, 0)],
                label: 'a²', tone: legTone, fill: true),
          if (s >= 1)
            Line('sb', <P>[P(0, 0), P(b, 0), P(b, -b), P(0, -b)],
                label: 'b²', tone: legTone, fill: true),
          if (s >= 2)
            Line('sc', <P>[P(0, a), P(b, 0), P(a + b, b), P(a, a + b)],
                label: 'c²', tone: hypTone, fill: true),
        ],
        dots: <Dot>[
          Dot('O', P(0, 0), label: 'right angle', tone: 'muted'),
          Dot('A', P(0, a), label: 'a', tone: 'accent', grab: 'legA'),
          Dot('B', P(b, 0), label: 'b', tone: 'main'),
        ],
      ),
    ],
    values: s == 0
        ? [
            Value('Leg a', a),
            Value('Leg b', b),
            Value('Hypotenuse c', c),
          ]
        : [
            Value('a² + b²', a * a + b * b),
            Value('c²', c * c),
          ],
  );
}