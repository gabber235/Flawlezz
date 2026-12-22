import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['The two curves', 'Equilibrium', 'Demand shifts'],
  inputs: [Input('shift', 'Demand increase', 2, min: 0, max: 4)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.number('shift');
  final moved = f.step == 2;
  final demand = <P>[for (var i = 0; i <= 10; i++) P(i.toDouble(), 10 - i.toDouble())];
  final supply = <P>[for (var i = 0; i <= 10; i++) P(i.toDouble(), 2 + i.toDouble())];
  final shifted = <P>[for (var i = 0; i <= 10; i++) P(i.toDouble(), 10 + s - i.toDouble())];
  final q2 = (8 + s) / 2;
  final p2 = 2 + q2;
  final qEq = moved ? q2 : 4.0;
  final pEq = moved ? p2 : 6.0;

  return Scene(
    caption: [
      'Demand falls as price rises; supply rises as price rises.',
      'The curves cross at the equilibrium price and quantity, where buyers and sellers agree.',
      'A rise in demand moves the curve right and creates a new, higher equilibrium.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10, unit: 'units'),
        y: Axis('Price', 0, 14, unit: '\$'),
        lines: <Line>[
          Line('supply', supply, label: 'Supply', tone: 'other'),
          Line('demand', demand, label: 'Demand', tone: moved ? 'muted' : 'main', dashed: moved),
          if (moved) Line('shifted', shifted, label: 'New demand', tone: 'accent'),
        ],
        dots: <Dot>[
          if (f.step >= 1) Dot('eq', P(qEq, pEq), label: 'Equilibrium', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Price', pEq, unit: '\$'),
      Value('Quantity', qEq, unit: 'units'),
    ],
  );
}