import 'dart:math';

import 'package:visual/visual.dart';

const double legB = 20;
const double originX = 48;
const double originY = 78;

Visual visual() => Visual(
  title: 'The Pythagorean theorem',
  steps: ['Triangle', 'Leg squares', 'Hypotenuse square', 'Compare areas'],
  inputs: [Input('leg', 'Leg a', 20, min: 12, max: 36, unit: 'units')],
);

Scene frame(Frame f) {
  final a = f.number('leg');
  final c = sqrt(a * a + legB * legB);

  final corner = P(originX, originY);
  final top = P(originX, originY - a);
  final right = P(originX + legB, originY);

  final shapes = <Shape>[];

  // Triangle, present in every step.
  shapes.add(Poly('tri', <P>[corner, right, top], closed: true));
  shapes.add(Poly('rightMark', <P>[
    P(originX, originY - 4),
    P(originX + 4, originY - 4),
    P(originX + 4, originY),
  ]));
  shapes.add(Seg('legA', corner, top, tone: 'accent', grab: 'leg'));
  shapes.add(Seg('legB', corner, right, tone: 'main'));
  shapes.add(Seg('hyp', top, right, tone: 'main'));

  if (f.step == 0) {
    final midX = originX + legB / 2;
    final midY = originY - a / 2;
    shapes.add(Label('la', P(originX - 8, originY - a / 2), 'a'));
    shapes.add(Label('lb', P(originX + 10, originY - 4), 'b'));
    shapes.add(Label(
      'lc',
      P(midX + 8 * a / c, midY - 8 * legB / c),
      'c',
    ));
  }

  if (f.step >= 1) {
    // Square on leg a (outward, to the left). Outline only so the label
    // sits on the plain background.
    shapes.add(Rect('sqA', P(originX - a, originY - a), a, a,
        tone: 'good', fill: false));
    shapes.add(Label('a2', P(originX - a / 2, originY - a / 2), 'a²'));

    // Square on leg b (outward, below). Outline only for the same reason.
    shapes.add(Rect('sqB', corner, legB, legB, tone: 'other', fill: false));
    shapes.add(Label('b2', P(originX + legB / 2, originY + legB / 2), 'b²'));
  }

  if (f.step >= 2) {
    // Square on the hypotenuse (outward, up and to the right).
    // Outward offset vector has length c: (a, -legB).
    final farTop = P(originX + a, originY - a - legB);
    final farRight = P(originX + legB + a, originY - legB);
    shapes.add(Poly('sqC', <P>[top, right, farRight, farTop],
        closed: true, fill: true, tone: 'main'));
    // Label at the centre of the hypotenuse square.
    shapes.add(Label(
      'c2',
      P(originX + (legB + a) / 2, originY - (a + legB) / 2),
      'c²',
    ));
  }

  final List<String> captions = [
    'A right triangle with legs a and b and hypotenuse c. Drag leg a to change it.',
    'Squares are drawn on the two legs. Their areas are a² and b².',
    'A square is drawn on the hypotenuse. Its area is c².',
    'The areas of the two smaller squares add up to the area of the largest: a² + b² = c².',
  ];

  final List<Value> values;
  switch (f.step) {
    case 0:
      values = [Value('Leg a', a, unit: 'units'), Value('Hypotenuse c', c, unit: 'units')];
      break;
    case 1:
      values = [Value('a²', a * a), Value('b²', legB * legB)];
      break;
    case 2:
      values = [
        Value('a²', a * a),
        Value('b²', legB * legB),
        Value('c²', c * c),
      ];
      break;
    default:
      values = [
        Value('a²', a * a),
        Value('b²', legB * legB),
        Value('a² + b²', a * a + legB * legB, tone: 'good'),
        Value('c²', c * c, tone: 'good'),
      ];
  }

  return Scene(
    caption: captions[f.step],
    parts: [Sketch(shapes)],
    values: values,
  );
}