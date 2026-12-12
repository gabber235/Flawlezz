import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Supply and demand',
  steps: ['Curves', 'Equilibrium', 'Shift demand'],
  inputs: [Input('shift', 'Demand shift', 0, min: -3, max: 3)],
);

double px(double q) => 20 + q * 13;
double py(double p) => 85 - p * 6.25;
double r1(double x) => (x * 10).round() / 10;

Scene frame(Frame f) {
  final s = f.number('shift');
  final step = f.step;
  final shapes = <Shape>[];

  // Axes
  shapes.add(Seg('xaxis', P(20, 85), P(152, 85), tone: 'muted', arrow: true));
  shapes.add(Seg('yaxis', P(20, 85), P(20, 6), tone: 'muted', arrow: true));
  shapes.add(Label('qname', P(150, 93), 'Quantity'));
  shapes.add(Label('pname', P(30, 3), 'Price'));

  // Faded original demand and equilibrium, shown after the shift step begins.
  if (step == 2) {
    final xg = px(5);
    final yg = py(5);
    shapes.add(Seg('oldDemand', P(px(0), py(9)), P(px(10), py(1)),
        tone: 'muted', dashed: true));
    shapes.add(Seg('oldQ', P(xg, yg), P(xg, 85), tone: 'muted', dashed: true));
    shapes.add(Seg('oldP', P(20, yg), P(xg, yg), tone: 'muted', dashed: true));
    shapes.add(Circle('oldDot', P(xg, yg), 1.8, tone: 'muted', fill: false));
  }

  // Supply: price = 1 + 0.8 * quantity
  shapes.add(Seg('supply', P(px(0), py(1)), P(px(10), py(9)), tone: 'other'));
  shapes.add(Label('sname', P(px(9) + 8, py(8.2) + 7), 'S', tone: 'other'));

  // Demand: price = (9 + shift) - 0.8 * quantity, draggable by the learner
  final qd = min(10.0, (9 + s) / 0.8);
  final pd = 9 + s - 0.8 * qd;
  shapes.add(Seg('demand', P(px(0), py(9 + s)), P(px(qd), py(pd)),
      tone: 'main', grab: 'shift'));
  const q6 = 6.0;
  final p6 = 9 + s - 0.8 * q6;
  shapes.add(Label('dname', P(px(q6) + 8, py(p6) - 6), 'D'));

  // Equilibrium: where the two curves cross
  final qe = (8 + s) / 1.6;
  final pe = 5 + s / 2;
  final xe = px(qe);
  final ye = py(pe);
  if (step >= 1) {
    shapes.add(Seg('eqQ', P(xe, ye), P(xe, 85), tone: 'accent', dashed: true));
    shapes.add(Seg('eqP', P(20, ye), P(xe, ye), tone: 'accent', dashed: true));
    shapes.add(Circle('eqDot', P(xe, ye), 2.2, tone: 'accent'));
    shapes.add(Label('eqQlab', P(xe, 93), 'Qe', tone: 'accent'));
    shapes.add(Label('eqPlab', P(11, ye), 'Pe', tone: 'accent'));
  }

  final captions = [
    'Supply slopes up: sellers offer more at higher prices. Demand slopes down: buyers want less.',
    'Equilibrium is where the curves cross. Quantity supplied equals quantity demanded at this price.',
    'Drag the demand line or use the slider. Faded dashed lines show the old equilibrium.',
  ];

  final values = <Value>[
    if (step >= 1) Value('Equilibrium quantity', r1(qe)),
    if (step >= 1) Value('Equilibrium price', r1(pe)),
    if (step == 2) Value('Shift', r1(s)),
  ];

  return Scene(
    caption: captions[step],
    parts: [Sketch(shapes)],
    values: values,
  );
}