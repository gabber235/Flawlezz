import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Demand shifts', 'New equilibrium'],
  inputs: [Input('shift', 'Demand shift', 2, min: 0, max: 4, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final shift = f.step == 0 ? 0.0 : f.number('shift');
  final qStar = 8 + shift;
  final pStar = 6 + shift / 2;
  final eqQ = f.step == 1 ? 8.0 : qStar;
  final eqP = f.step == 1 ? 6.0 : pStar;

  final demand = [for (var i = 0; i <= 56; i++) P(i / 4, 10 + shift - 0.5 * (i / 4))];
  final oldDemand = [for (var i = 0; i <= 56; i++) P(i / 4, 10 - 0.5 * (i / 4))];
  final supply = [for (var i = 0; i <= 56; i++) P(i / 4, 2 + 0.5 * (i / 4))];

  final lines = <Line>[
    Line('supply', supply, label: 'Supply', tone: 'other'),
    Line('demand', demand, label: 'Demand', tone: f.step == 0 ? 'main' : 'accent'),
    Line('guideP', [P(0, eqP), P(eqQ, eqP)], tone: 'muted', dashed: true),
    Line('guideQ', [P(eqQ, 0), P(eqQ, eqP)], tone: 'muted', dashed: true),
  ];
  if (f.step > 0) {
    lines.add(Line('oldDemand', oldDemand, label: 'Old demand', tone: 'muted', dashed: true));
  }

  final dots = <Dot>[
    Dot(
      'eq',
      P(eqQ, eqP),
      label: f.step == 1 ? 'Old equilibrium' : f.step == 2 ? 'New equilibrium' : 'Equilibrium',
      tone: f.step == 1 ? 'muted' : f.step == 2 ? 'good' : 'accent',
    ),
  ];

  return Scene(
    caption: [
      'Demand falls as price rises and supply rises with price. They cross at the equilibrium.',
      'Demand shifts right: buyers want more at every price, so at the old price there is a shortage.',
      'The market settles at a higher price and quantity, where the new demand meets supply.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 14, unit: 'units'),
        y: Axis('Price', 0, 16, unit: '\$'),
        lines: lines,
        dots: dots,
      ),
    ],
    values: [
      Value('Quantity', (eqQ * 10).round() / 10),
      Value('Price', (eqP * 10).round() / 10),
    ],
  );
}