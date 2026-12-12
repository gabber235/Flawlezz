import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Starting equilibrium', 'Shift demand', 'New equilibrium'],
  inputs: [Input('shift', 'Demand shift', 20, min: -30, max: 40, unit: '')],
  look: 'studio',
);

List<P> demandPts(double a) {
  final top = a < 100 ? a : 100.0;
  return [for (var i = 0; i <= 40; i++) P(top * i / 40, a - top * i / 40)];
}

List<P> supplyPts() =>
    [for (var i = 0; i <= 40; i++) P(100.0 * i / 40, 20 + 100.0 * i / 40)];

Scene frame(Frame f) {
  const base = 80.0;
  final shift = f.step == 0 ? 0.0 : f.number('shift');
  final a = base + shift;

  // Supply: P = 20 + Q. Demand: P = a - Q. Equilibrium where they cross.
  final q = (a - 20) / 2;
  final p = (a + 20) / 2;
  final baseQ = (base - 20) / 2;
  final baseP = (base + 20) / 2;

  final caption = [
    'Supply rises with price and demand falls with price; they meet at one point.',
    'Demand shifts by ${shift.round()}: buyers want more or less at every price.',
    shift > 0
        ? 'Price and quantity both rise at the new equilibrium.'
        : shift < 0
            ? 'Price and quantity both fall at the new equilibrium.'
            : 'No shift, so the equilibrium stays put.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 100, unit: 'units'),
        y: Axis('Price', 0, 140),
        lines: [
          Line('supply', supplyPts(), label: 'Supply', tone: 'other'),
          if (f.step > 0)
            Line('oldDemand', demandPts(base),
                label: 'Old demand', tone: 'muted', dashed: true),
          Line('demand', demandPts(a),
              label: 'Demand', tone: f.step == 0 ? 'main' : 'accent'),
        ],
        dots: [
          if (f.step > 0)
            Dot('baseEq', P(baseQ, baseP), label: 'Old', tone: 'muted'),
          Dot('eq', P(q, p), label: 'Equilibrium', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Price', p),
      Value('Quantity', q),
    ],
  );
}