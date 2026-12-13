import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Starting market', 'Demand shifts', 'New equilibrium'],
  inputs: [Input('shift', 'Demand shift', 0, min: -3, max: 3)],
  look: 'studio',
);

double r1(double x) => (x * 10).round() / 10;

List<P> demandLine(double s) {
  final pts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final q = 10.0 * i / 40;
    final p = 10 + s - q;
    if (p >= 0 && p <= 10) pts.add(P(q, p));
  }
  return pts;
}

List<P> supplyLine() {
  final pts = <P>[];
  for (var i = 0; i <= 40; i++) {
    final q = 10.0 * i / 40;
    pts.add(P(q, 1 + 0.5 * q));
  }
  return pts;
}

Scene frame(Frame f) {
  final s = f.step == 0 ? 0.0 : f.number('shift');
  final q = (9 + s) / 1.5;
  final p = 1 + 0.5 * q;
  return Scene(
    caption: [
      'Demand falls as price rises; supply rises. They cross at the equilibrium.',
      'Demand moves by the shift set below. The old curve stays dashed for comparison.',
      'The curves cross at a new price and quantity. Drag the shift to see how it moves.',
    ][f.step],
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10, unit: 'units'),
        y: Axis('Price', 0, 10, unit: '\$'),
        lines: <Line>[
          if (f.step > 0) Line('dOld', demandLine(0), label: 'Old demand', tone: 'muted', dashed: true),
          Line('demand', demandLine(s), label: 'Demand', tone: 'other'),
          Line('supply', supplyLine(), label: 'Supply', tone: 'main'),
          Line('qg', [P(q, 0), P(q, p)], tone: 'muted', dashed: true),
          Line('pg', [P(0, p), P(q, p)], tone: 'muted', dashed: true),
        ],
        dots: <Dot>[Dot('eq', P(q, p), label: 'Equilibrium', tone: 'accent')],
      ),
    ],
    values: [Value('Price', r1(p)), Value('Quantity', r1(q))],
  );
}