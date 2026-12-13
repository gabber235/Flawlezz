import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Curves', 'Equilibrium', 'Shift demand'],
  inputs: [Input('shift', 'Demand shift', 0, min: -40, max: 40)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.number('shift');
  final qe = (80 + s) / 2;
  final pe = 20 + qe;
  final qMax = (100 + s).clamp(0.0, 100.0).toDouble();

  final supplyPts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final q = 100.0 * i / 40;
    supplyPts.add(P(q, 20 + q));
  }

  final demandPts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final q = qMax * i / 40;
    demandPts.add(P(q, 100 + s - q));
  }

  final caption = [
    'Supply rises with price; demand falls with price.',
    'Equilibrium is where the two curves cross.',
    'Change the shift to move demand and watch the new equilibrium.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 100, unit: 'units'),
        y: Axis('Price', 0, 160, unit: '\$'),
        lines: [
          Line('supply', supplyPts, label: 'Supply', tone: 'main'),
          Line('demand', demandPts, label: 'Demand', tone: 'other'),
          if (f.step >= 1)
            Line('qdrop', <P>[P(qe, 0), P(qe, pe)], label: '', dashed: true, tone: 'muted'),
          if (f.step >= 1)
            Line('pdrop', <P>[P(0, pe), P(qe, pe)], label: '', dashed: true, tone: 'muted'),
        ],
        dots: [
          if (f.step >= 1) Dot('eq', P(qe, pe), label: 'Equilibrium', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Price', pe, unit: '\$'),
      Value('Quantity', qe, unit: 'units'),
    ],
  );
}