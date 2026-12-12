import 'dart:math';

import 'package:visual/visual.dart';

const double legB = 3; // the other leg, held fixed

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: ['Right triangle', 'Squares on sides', 'Compare areas'],
  inputs: [Input('a', 'Leg a', 4, min: 1, max: 8)],
  look: 'studio',
);

String num2(double x) =>
    x == x.roundToDouble() ? x.toInt().toString() : x.toStringAsFixed(2);

// Closed outline through the corners: the corners plus the first one again.
List<P> outline(List<P> corners) {
  final out = <P>[];
  for (final p in corners) {
    out.add(p);
  }
  out.add(corners[0]);
  return out;
}

Scene frame(Frame f) {
  final a = f.number('a');
  final b = legB;
  final c = sqrt(a * a + b * b);
  final s = f.step;

  // Corners in unit coordinates, y up. The right angle is at the origin.
  final origin = P(0.0, 0.0);
  final top = P(0.0, b); // end of leg b
  final right = P(a, 0.0); // end of leg a

  // Squares. The square on c sits outward from the hypotenuse.
  final squareA = <P>[P(0.0, 0.0), P(a, 0.0), P(a, -a), P(0.0, -a)];
  final squareB = <P>[P(0.0, 0.0), P(-b, 0.0), P(-b, b), P(0.0, b)];
  final squareC = <P>[
    P(0.0, b),
    P(a, 0.0),
    P(a + b, a),
    P(b, a + b),
  ];

  // Square view box centred on the figure, so both axes scale equally.
  final span = max(a + 2 * b, 2 * a + b) + 1.0;
  final cx = a / 2;
  final cy = b / 2;

  final sqTone = s == 2 ? 'good' : 'accent';

  final captions = <String>[
    'A right triangle with legs a and b. The legs meet at the right angle; c is the hypotenuse.',
    'Build a square on each side. Each square has an area equal to its side length squared.',
    '${num2(a * a)} + ${num2(b * b)} = ${num2(a * a + b * b)}: the two small squares together fill the large one.',
  ];

  final lines = <Line>[
    Line('legA', <P>[origin, right], label: s == 0 ? 'a' : '', tone: 'main'),
    Line('legB', <P>[origin, top], label: s == 0 ? 'b' : '', tone: 'main'),
    Line('hyp', <P>[right, top], label: s == 0 ? 'c' : '', tone: 'main'),
    if (s >= 1)
      Line(
        'sqA',
        outline(squareA),
        label: s == 1 ? 'a²' : num2(a * a),
        tone: sqTone,
      ),
    if (s >= 1)
      Line(
        'sqB',
        outline(squareB),
        label: s == 1 ? 'b²' : num2(b * b),
        tone: sqTone,
      ),
    if (s >= 1)
      Line(
        'sqC',
        outline(squareC),
        label: s == 1 ? 'c²' : num2(a * a + b * b),
        tone: sqTone,
      ),
  ];

  final List<Value> values = s == 0
      ? <Value>[
          Value('Leg a', a),
          Value('Leg b', b),
          Value('Hypotenuse c', c),
        ]
      : s == 1
          ? <Value>[
              Value('Area a²', a * a),
              Value('Area b²', b * b),
              Value('Area c²', a * a + b * b),
            ]
          : <Value>[
              Value('a²', a * a),
              Value('b²', b * b),
              Value('a² + b²', a * a + b * b),
              Value('c²', a * a + b * b),
            ];

  return Scene(
    caption: captions[s],
    parts: [
      Chart(
        x: Axis('x', cx - span / 2, cx + span / 2),
        y: Axis('y', cy - span / 2, cy + span / 2),
        lines: lines,
        dots: <Dot>[],
        arrows: <Arrow>[],
      ),
    ],
    values: values,
  );
}