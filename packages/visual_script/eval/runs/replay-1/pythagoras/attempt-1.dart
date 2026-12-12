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

Scene frame(Frame f) {
  final a = f.number('a');
  final b = legB;
  final c = sqrt(a * a + b * b);
  final s = f.step;

  // Geometry in unit coordinates, y up. c0 is the right angle.
  final c0 = [0.0, 0.0];
  final ca = [0.0, b];
  final cb = [a, 0.0];
  final nx = b; // outward normal of the hypotenuse, length c
  final ny = a;

  final squareOnA = [c0, cb, [a, -a], [0.0, -a]];
  final squareOnB = [c0, [-b, 0.0], [-b, b], ca];
  final squareOnC = [ca, cb, [a + nx, ny], [nx, b + ny]];
  final triangle = [c0, cb, ca];

  // Fit everything (squares included) into the sketch box, same scale every step.
  final allPts = [...squareOnA, ...squareOnB, ...squareOnC];
  final minX = allPts.map((p) => p[0]).reduce((p, q) => p < q ? p : q);
  final maxX = allPts.map((p) => p[0]).reduce((p, q) => p > q ? p : q);
  final minY = allPts.map((p) => p[1]).reduce((p, q) => p < q ? p : q);
  final maxY = allPts.map((p) => p[1]).reduce((p, q) => p > q ? p : q);
  final double scale = min(150 / (maxX - minX), 84 / (maxY - minY));
  final midX = (minX + maxX) / 2;
  final midY = (minY + maxY) / 2;

  double px(double x) => 80 + (x - midX) * scale;
  double py(double y) => 50 - (y - midY) * scale;
  List<P> poly(List<List<double>> pts) =>
      pts.map((p) => P(px(p[0]), py(p[1]))).toList();

  final captions = [
    'A right triangle with legs a and b. The legs meet at the right angle; c is the hypotenuse.',
    'Build a square on each side. Each square has an area equal to its side length squared.',
    '${num2(a * a)} + ${num2(b * b)} = ${num2(a * a + b * b)}: the two small squares together fill the large one.',
  ];

  return Scene(
    caption: captions[s],
    parts: [
      Sketch([
        Poly('tri', poly(triangle), closed: true),
        if (s >= 1) Poly('sqA', poly(squareOnA), closed: true),
        if (s >= 1) Poly('sqB', poly(squareOnB), closed: true),
        if (s >= 1) Poly('sqC', poly(squareOnC), closed: true),

        // Side labels (step 0)
        if (s == 0) Label('sideA', P(px(a / 2), py(0) + 9), 'a'),
        if (s == 0) Label('sideB', P(px(0) - 9, py(b / 2)), 'b'),
        if (s == 0) Label('sideC', P(px(a / 2) + 7, py(b / 2) - 7), 'c'),

        // Area labels (steps 1 and 2)
        if (s == 1)
          Label('areaA', P(px(a / 2), py(-a / 2)), 'a²'),
        if (s == 1)
          Label('areaB', P(px(-b / 2), py(b / 2)), 'b²'),
        if (s == 1)
          Label('areaC', P(px((a + b) / 2), py((a + b) / 2)), 'c²'),
        if (s == 2)
          Label('areaA', P(px(a / 2), py(-a / 2)), num2(a * a)),
        if (s == 2)
          Label('areaB', P(px(-b / 2), py(b / 2)), num2(b * b)),
        if (s == 2)
          Label('areaC', P(px((a + b) / 2), py((a + b) / 2)), num2(a * a + b * b)),
      ]),
    ],
    values: s == 0
        ? [Value('Leg a', a), Value('Leg b', b), Value('Hypotenuse c', c)]
        : s == 1
            ? [
                Value('Area a²', a * a),
                Value('Area b²', b * b),
                Value('Area c²', a * a + b * b),
              ]
            : [
                Value('a²', a * a),
                Value('b²', b * b),
                Value('a² + b²', a * a + b * b),
                Value('c²', a * a + b * b),
              ],
  );
}