import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: ['Legs', 'Hypotenuse', 'Compare'],
  inputs: [Input('a', 'Leg a', 8, min: 2, max: 10, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final a = f.integer('a').toDouble();
  const b = 6.0;
  final c = sqrt(a * a + b * b);

  // Leg squares stay on a calm tone at step 2 so their labels keep contrast.
  final legTone = f.step == 0 ? 'accent' : 'muted';
  final hypTone = f.step == 2 ? 'good' : (f.step == 1 ? 'accent' : 'muted');

  Line sq(String id, List<P> pts, String tone, String label) =>
      Line(id, pts, label: label, tone: tone, fill: true);

  final lines = <Line>[
    Line('tri', [P(0, 0), P(a, 0), P(0, b), P(0, 0)],
        label: 'Triangle', tone: 'main'),
    sq('sqA', [P(0, 0), P(a, 0), P(a, -a), P(0, -a)], legTone, 'a²'),
    sq('sqB', [P(0, 0), P(0, b), P(-b, b), P(-b, 0)], legTone, 'b²'),
    sq('sqC', [P(a, 0), P(0, b), P(b, a + b), P(a + b, a)], hypTone, 'c²'),
  ];

  final caption = [
    'Squares on the legs have areas a² and b².',
    'The square on the hypotenuse has area c².',
    'Areas: ${(a * a).round()} + ${(b * b).round()} = ${(c * c).round()}, so a² + b² = c².',
  ][f.step];

  final values = <Value>[
    Value('a²', a * a),
    Value('b²', b * b),
    if (f.step >= 1) Value('c²', c * c),
  ];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('x', -12, 20),
        y: Axis('y', -12, 20),
        lines: lines,
        dots: <Dot>[
          Dot('A', P(a, 0), label: 'a', tone: 'main', grab: 'a'),
        ],
      ),
    ],
    values: values,
  );
}