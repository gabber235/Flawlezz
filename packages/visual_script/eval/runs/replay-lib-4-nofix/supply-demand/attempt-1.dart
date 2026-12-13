import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Demand shifts', 'New equilibrium'],
  inputs: [Input('shift', 'Demand shift', 0, min: 0, max: 3, unit: '')],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step == 0 ? 0.0 : f.number('shift');
  final eqQ = 8 + s;
  final eqP = 6 + 0.5 * s;

  final demand = Line(
    'demand',
    [for (var i = 0; i <= 24; i++) P(i * 0.5, 10 + s - 0.5 * i * 0.5)],
    label: 'Demand',
    tone: f.step == 0 ? 'main' : 'accent',
  );
  final supply = Line(
    'supply',
    [for (var i = 0; i <= 24; i++) P(i * 0.5, 2 + 0.5 * i * 0.5)],
    label: 'Supply',
    tone: 'other',
  );

  final dots = <Dot>[
    Dot('eq', P(eqQ, eqP), label: 'Equilibrium', tone: 'accent'),
    if (f.step >= 1) Dot('old', P(8, 6), label: 'Old price', tone: 'muted'),
  ];

  final captions = [
    'Demand falls as price rises, and supply rises with price. They cross at the equilibrium.',
    'Demand has shifted right: buyers want more at every price.',
    'The new equilibrium has a higher price and a higher quantity.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 12, unit: 'units'),
        y: Axis('Price', 0, 14, unit: '\$'),
        lines: [supply, demand],
        dots: dots,
      ),
    ],
    values: [
      Value('Price', eqP),
      Value('Quantity', eqQ),
    ],
  );
}