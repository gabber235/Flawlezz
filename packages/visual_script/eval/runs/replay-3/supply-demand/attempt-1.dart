import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Find the crossing', 'Shift demand', 'Read the new equilibrium'],
  inputs: [Input('shift', 'Demand shift', 0, min: -6, max: 6)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step == 0 ? 0.0 : f.integer('shift').toDouble();
  final qe = 12 + s;
  final pe = 8 + 0.5 * s;
  final dMax = 2 * (14 + s);

  final demand = <P>[];
  for (double q = 0; q <= 24 && q <= dMax; q += 0.5) {
    demand.add(P(q, 14 + s - 0.5 * q));
  }
  final supply = <P>[];
  for (double q = 0; q <= 24; q += 0.5) {
    supply.add(P(q, 2 + 0.5 * q));
  }

  final String caption;
  if (f.step == 0) {
    caption = 'Supply and demand cross at one price, where the quantity bought equals the quantity sold.';
  } else if (f.step == 1) {
    caption = 'A shift moves the whole demand curve. Move the slider to shift demand right or left.';
  } else if (s > 0) {
    caption = 'Demand shifted right, so the price and the quantity both rise.';
  } else if (s < 0) {
    caption = 'Demand shifted left, so the price and the quantity both fall.';
  } else {
    caption = 'No shift, so the crossing stays where it was.';
  }

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 24, unit: 'units'),
        y: Axis('Price', 0, 24, unit: '\$'),
        lines: [
          Line('supply', supply, label: 'Supply', tone: 'main'),
          Line('demand', demand, label: 'Demand', tone: 'accent'),
          Line('guide-p', [P(0, pe), P(qe, pe)], label: '', tone: 'muted', dashed: true),
          Line('guide-q', [P(qe, pe), P(qe, 0)], label: '', tone: 'muted', dashed: true),
        ],
        dots: [
          Dot('eq', P(qe, pe), label: 'Equilibrium', tone: 'good'),
        ],
      ),
    ],
    values: [
      Value('Equilibrium price', pe, unit: '\$'),
      Value('Equilibrium quantity', qe, unit: 'units'),
    ],
  );
}