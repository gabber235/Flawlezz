import 'package:visual/visual.dart';

double xOf(double q) => 20 + q * 1.3;
double yOf(double p) => 85 - p * 0.75;
double r1(double v) => (v * 10).round() / 10;

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Equilibrium', 'Shift demand', 'New equilibrium'],
  inputs: [Input('demand', 'Demand intercept', 80, min: 40, max: 100)],
);

Scene frame(Frame f) {
  final d = f.number('demand');
  final qe = d - 20; // demand: P = d - 0.5Q, supply: P = 20 + 0.5Q
  final pe = 10 + 0.5 * d;
  final qEnd = d * 2 < 100 ? d * 2 : 100.0; // keep demand line above P = 0
  final demandEndP = d - 0.5 * qEnd;
  final labelY = yOf(d) - 6 < 5 ? 5.0 : yOf(d) - 6;

  // Baseline equilibrium for the starting demand (intercept 80).
  const qb = 60.0;
  const pb = 50.0;

  final step = f.step;
  final showBase = step >= 1;
  final showOld = step == 2;

  const captions = [
    'Demand falls as price rises. Supply rises with price. They cross at one equilibrium.',
    'The dashed line is the original demand. Drag the solid demand line to shift it.',
    'Demand has moved. The market settles at a new price and quantity.',
  ];

  return Scene(
    caption: captions[step],
    parts: [
      Sketch([
        Seg('axisX', P(20, 85), P(150, 85), tone: 'muted', arrow: true),
        Seg('axisY', P(20, 85), P(20, 8), tone: 'muted', arrow: true),
        Label('quantity', P(138, 79), 'Quantity', tone: 'muted'),
        Label('price', P(30, 5), 'Price', tone: 'muted'),

        Seg('supply', P(xOf(0), yOf(20)), P(xOf(100), yOf(70)), tone: 'other'),
        Label('s', P(146, 26), 'S', tone: 'other'),

        if (showBase)
          Seg('baseDemand', P(xOf(0), yOf(80)), P(xOf(100), yOf(30)),
              tone: 'muted', dashed: true),

        Seg('demand', P(xOf(0), yOf(d)), P(xOf(qEnd), yOf(demandEndP)),
            tone: 'accent', grab: 'demand'),
        Label('d', P(28, labelY), 'D', tone: 'accent'),

        Seg('guideP', P(20, yOf(pe)), P(xOf(qe), yOf(pe)),
            tone: 'muted', dashed: true),
        Seg('guideQ', P(xOf(qe), yOf(pe)), P(xOf(qe), 85),
            tone: 'muted', dashed: true),
        Circle('eq', P(xOf(qe), yOf(pe)), 2.5, tone: 'main'),
        Label('pe', P(10, yOf(pe)), 'Pe'),
        Label('qe', P(xOf(qe), 92), 'Qe'),

        if (showOld)
          Circle('oldEq', P(xOf(qb), yOf(pb)), 2, tone: 'muted', fill: false),
      ]),
    ],
    values: [
      Value('Price', r1(pe)),
      Value('Quantity', r1(qe)),
      if (step == 2) Value('Price change', r1(pe - pb)),
    ],
  );
}