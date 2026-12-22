import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Shift demand'],
  inputs: [Input('shift', 'Demand shift', 0, min: -2, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step == 0 ? 0.0 : f.number('shift');
  final qStar = (8 + s) / 2;
  final pStar = (12 + s) / 2;
  final qMax = s >= 0 ? 10.0 : 10 + s; // keep demand price above zero

  final demand = <P>[
    for (var i = 0; i <= 40; i++) P(qMax * i / 40, 10 + s - qMax * i / 40),
  ];
  final supply = <P>[
    for (var i = 0; i <= 40; i++) P(10 * i / 40, 2 + 10 * i / 40),
  ];

  final caption = f.step == 0
      ? 'Demand falls as price rises, and supply rises with price. They cross at the equilibrium.'
      : s > 0
          ? 'Demand shifts right. The new equilibrium has a higher price and a larger quantity.'
          : s < 0
              ? 'Demand shifts left. The new equilibrium has a lower price and a smaller quantity.'
              : 'No shift: the curves still cross at the original equilibrium.';

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10),
        y: Axis('Price', 0, 13),
        lines: [
          Line('S', supply, label: 'Supply', tone: 'other'),
          Line('D', demand, label: 'Demand', tone: f.step == 1 ? 'accent' : 'main'),
          if (f.step == 1 && s != 0)
            Line('D0', [P(0, 10), P(10, 0)], label: 'Old demand', tone: 'muted', dashed: true),
          Line('qg', [P(qStar, 0), P(qStar, pStar)], label: 'Q*', tone: 'muted', dashed: true),
          Line('pg', [P(0, pStar), P(qStar, pStar)], label: 'P*', tone: 'muted', dashed: true),
        ],
        dots: [Dot('eq', P(qStar, pStar), label: 'Equilibrium', tone: 'accent')],
      ),
    ],
    values: [
      Value('Price', pStar.toStringAsFixed(1)),
      Value('Quantity', qStar.toStringAsFixed(1)),
    ],
  );
}