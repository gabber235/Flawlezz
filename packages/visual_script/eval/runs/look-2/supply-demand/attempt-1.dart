import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Shift demand'],
  inputs: [Input('shift', 'Demand shift', 0, min: -2, max: 2)],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step == 0 ? 0.0 : f.number('shift');
  final q = (10 + s) / 2;
  final p = 2 + q;
  final rounded = (p * 100).round() / 100;
  final qRounded = (q * 100).round() / 100;

  final String caption;
  if (f.step == 0) {
    caption = 'Where demand meets supply, the market settles at one price and one quantity.';
  } else if (s == 0) {
    caption = 'Move the slider to shift demand. At zero shift, demand is the original curve.';
  } else {
    final dir = s > 0 ? 'right' : 'left';
    final more = s > 0 ? 'more' : 'less';
    caption = 'Demand shifts $dir: at each price, buyers want $more, so the equilibrium moves.';
  }

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10, unit: 'units'),
        y: Axis('Price', 0, 14, unit: '\$'),
        lines: [
          Line('supply', [for (var i = 0; i <= 20; i++) P(i / 2, 2 + i / 2)],
              label: 'Supply', tone: 'good'),
          Line('demand', [for (var i = 0; i <= 20; i++) P(i / 2, 12 + s - i / 2)],
              label: 'Demand', tone: 'accent'),
          if (s != 0)
            Line('old', [for (var i = 0; i <= 20; i++) P(i / 2, 12 - i / 2)],
                label: 'Original demand', tone: 'muted', dashed: true),
        ],
        dots: [Dot('eq', P(q, p), label: 'Equilibrium', tone: 'main')],
      ),
    ],
    values: [
      Value('Price', rounded, unit: '\$'),
      Value('Quantity', qRounded, unit: 'units'),
    ],
  );
}