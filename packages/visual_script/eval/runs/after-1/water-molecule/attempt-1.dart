import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms and bonds', 'Bent shape', 'Partial charges'],
  look: 'studio',
);

Scene frame(Frame f) {
  final s = f.step;

  // Half of the 104.5 degree H-O-H angle, measured from the vertical axis.
  final half = 52.25 * pi / 180;
  final bond = 1.4;
  final dx = sin(half) * bond;
  final dy = cos(half) * bond;

  return Scene(
    caption: [
      'Oxygen bonds to two hydrogen atoms, giving the formula H2O.',
      'The two O-H bonds form a bent shape with an angle of 104.5 degrees, not a straight line.',
      'Oxygen pulls shared electrons toward itself, so it gets a partial negative charge (δ−) and each hydrogen gets a partial positive charge (δ+). The uneven charge makes water polar.',
    ][s],
    parts: [
      Diagram(
        things: [
          Atom('o', 'O', at: P(0, 0), tone: s == 2 ? 'accent' : 'main'),
          Atom('h1', 'H', at: P(-dx, dy)),
          Atom('h2', 'H', at: P(dx, dy)),
          if (s >= 1)
            Node('angle', '104.5°', at: P(0, 0.45), shape: 'pill', tone: 'muted'),
          if (s == 2)
            Node('dNeg', 'δ−', at: P(0, -1.0), shape: 'pill', tone: 'accent'),
          if (s == 2)
            Node('dPos1', 'δ+', at: P(-dx - 0.9, dy + 0.1), shape: 'pill', tone: 'other'),
          if (s == 2)
            Node('dPos2', 'δ+', at: P(dx + 0.9, dy + 0.1), shape: 'pill', tone: 'other'),
        ],
        links: [
          Link('o', 'h1', style: 'bond'),
          Link('o', 'h2', style: 'bond'),
        ],
      ),
    ],
    values: [
      Value('Formula', 'H2O'),
      if (s >= 1) Value('Bond angle', '104.5°', unit: ''),
      if (s == 2) Value('Polar', 'yes'),
    ],
  );
}