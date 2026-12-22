import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Market today', 'Demand shifts right', 'New equilibrium'],
  inputs: [Input('shift', 'Demand shift', 2, min: 0, max: 3)],
  look: 'studio',
);

Scene frame(Frame f) {
  final shifted = f.step > 0;
  final s = shifted ? f.number('shift') : 0.0;
  final qStar = 4 + s / 2;
  final pStar = 6 + s / 2;

  final supply = <P>[for (var i = 0; i <= 20; i++) P(i * 0.5, 2 + i * 0.5)];
  final demand = <P>[for (var i = 0; i <= 20; i++) P(i * 0.5, 10 + s - i * 0.5)];
  final oldDemand = <P>[for (var i = 0; i <= 20; i++) P(i * 0.5, 10 - i * 0.5)];

  return Scene(
    caption: [
      'Demand falls as price rises, and supply rises with price. They meet at one price.',
      'Higher incomes or new tastes move demand right: more is wanted at every price.',
      'At the new meeting point, quantity and price both rise.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10, unit: 'units'),
        y: Axis('Price', 0, 14, unit: '\$'),
        lines: [
          Line('supply', supply, label: 'Supply', tone: 'other'),
          Line('demand', demand, label: 'Demand', tone: 'accent'),
          if (shifted)
            Line('old', oldDemand, label: 'Old demand', tone: 'muted', dashed: true),
          Line('guideQ', [P(qStar, 0), P(qStar, pStar)], label: '', tone: 'muted', dashed: true),
          Line('guideP', [P(0, pStar), P(qStar, pStar)], label: '', tone: 'muted', dashed: true),
        ],
        dots: [
          Dot('eq', P(qStar, pStar), label: 'Equilibrium', tone: 'good'),
          if (shifted) Dot('oldEq', P(4, 6), label: 'Old', tone: 'muted'),
        ],
      ),
    ],
    values: [
      Value('Price', pStar, unit: '\$'),
      Value('Quantity', qStar),
    ],
  );
}