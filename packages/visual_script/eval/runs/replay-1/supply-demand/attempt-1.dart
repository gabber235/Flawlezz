import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Shift demand', 'Compare'],
  inputs: [
    Input('shift', 'Demand shift', 0, min: -4, max: 4),
  ],
  look: 'studio',
);

// Supply:  P = 2 + Q
// Demand:  P = 12 + shift - Q
// Equilibrium: 2 + Q = 12 + shift - Q  =>  Q = (10 + shift) / 2,  P = 2 + Q

Scene frame(Frame f) {
  final s = f.number('shift');
  final qStar = (10 + s) / 2;
  final pStar = 2 + qStar;

  // Original equilibrium (shift 0): Q = 5, P = 7
  const qOrig = 5.0;
  const pOrig = 7.0;

  final qChange = qStar - qOrig;
  final pChange = pStar - pOrig;

  // Demand line ends where its price reaches 0, or at Q = 10
  final qMax = (12 + s) < 10 ? 12 + s : 10.0;

  final demandTone = f.step == 0 ? 'other' : 'accent';

  final String caption;
  if (f.step == 0) {
    caption =
        'Supply rises with price and demand falls with it. '
        'The curves cross at one equilibrium price and quantity.';
  } else if (f.step == 1) {
    caption =
        'Drag the slider or the equilibrium dot. '
        'Positive shifts move demand right; negative shifts move it left.';
  } else if (s == 0) {
    caption = 'Demand has not moved, so the market stays at the original equilibrium.';
  } else {
    final priceWord = pChange >= 0 ? 'higher' : 'lower';
    final quantityWord = qChange >= 0 ? 'higher' : 'lower';
    caption =
        'The new equilibrium has a $priceWord price (${pStar.toStringAsFixed(1)}) '
        'and a $quantityWord quantity (${qStar.toStringAsFixed(1)}).';
  }

  return Scene(
    caption: caption,
    parts: [
      Chart(
        x: Axis('Quantity', 0, 10, unit: 'units'),
        y: Axis('Price', 0, 18, unit: '\$'),
        lines: [
          Line('supply', [P(0, 2), P(10, 12)], label: 'Supply', tone: 'main'),
          if (f.step >= 1)
            Line(
              'orig',
              [P(0, 12), P(10, 2)],
              label: 'Original demand',
              tone: 'muted',
              dashed: true,
            ),
          Line(
            'demand',
            [P(0, 12 + s), P(qMax, 12 + s - qMax)],
            label: 'Demand',
            tone: demandTone,
          ),
          Line(
            'guideQ',
            [P(qStar, 0), P(qStar, pStar)],
            tone: 'muted',
            dashed: true,
          ),
          Line(
            'guideP',
            [P(0, pStar), P(qStar, pStar)],
            tone: 'muted',
            dashed: true,
          ),
        ],
        dots: [
          Dot(
            'eq',
            P(qStar, pStar),
            label: 'Equilibrium',
            tone: 'good',
            grab: 'shift',
          ),
        ],
      ),
    ],
    values: [
      Value('Price', pStar, unit: '\$'),
      Value('Quantity', qStar, unit: 'units'),
      Value('Price change', pChange, unit: '\$'),
      Value('Quantity change', qChange, unit: 'units'),
    ],
  );
}