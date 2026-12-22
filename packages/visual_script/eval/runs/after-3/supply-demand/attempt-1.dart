import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['The two curves', 'Equilibrium', 'Shift demand'],
  inputs: [Input('shift', 'Demand shift', 0, min: -40, max: 40)],
  look: 'studio',
);

double roundTo1(double x) => (x * 10).round() / 10;

List<P> demandPts(double a) {
  final qmax = min(a, 100.0);
  return [
    for (var i = 0; i <= 40; i++) P(qmax * i / 40, a - qmax * i / 40),
  ];
}

List<P> supplyPts() => [
  for (var i = 0; i <= 40; i++) P(100.0 * i / 40, 20 + 100.0 * i / 40),
];

Scene frame(Frame f) {
  final s = f.step == 2 ? f.number('shift') : 0.0;
  final a = 100.0 + s; // demand intercept; base demand is P = 100 - Q
  const c = 20.0; // supply intercept; supply is P = 20 + Q
  final q = (a - c) / 2;
  final p = c + q;

  final captions = [
    'Demand slopes down: buyers want less at higher prices. Supply slopes up: sellers offer more.',
    'The curves cross at one point. That price clears the market.',
    s == 0
        ? 'Demand has not moved yet. Drag the slider to shift it.'
        : 'Demand ${s > 0 ? 'rises' : 'falls'} by ${s.abs().round()}: the new price is \$${roundTo1(p)} and the quantity is ${roundTo1(q)}.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 100, unit: 'units'),
        y: Axis('Price', 0, 140, unit: '\$'),
        lines: [
          Line('demand', demandPts(a), label: 'Demand', tone: 'main'),
          Line('supply', supplyPts(), label: 'Supply', tone: 'other'),
          if (s != 0)
            Line('demand0', demandPts(100.0),
                label: 'Old demand', tone: 'muted', dashed: true),
          if (f.step >= 1)
            Line('dropQ', [P(q, 0.0), P(q, p)], tone: 'muted', dashed: true),
          if (f.step >= 1)
            Line('dropP', [P(0.0, p), P(q, p)], tone: 'muted', dashed: true),
        ],
        dots: [
          if (f.step >= 1)
            Dot('eq', P(q, p), label: 'Equilibrium', tone: 'accent'),
          if (s != 0 && f.step == 2)
            Dot('eq0', P(40.0, 60.0), label: 'Old equilibrium', tone: 'muted'),
        ],
      ),
    ],
    values: [
      if (f.step >= 1) Value('Price', roundTo1(p), unit: '\$'),
      if (f.step >= 1) Value('Quantity', roundTo1(q), unit: 'units'),
    ],
  );
}