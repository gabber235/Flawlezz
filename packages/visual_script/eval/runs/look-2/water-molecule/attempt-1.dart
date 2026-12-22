import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Two H, one O', 'Bent shape', 'Partial charges'],
  look: 'lab',
);

Scene frame(Frame f) {
  // Half of the 104.5 degree H-O-H angle, measured from the vertical.
  final half = 104.5 * pi / 360;
  final dx = sin(half);
  final dy = cos(half);
  final charged = f.step == 2;

  return Scene(
    caption: [
      'Water is one oxygen atom bonded to two hydrogen atoms.',
      'The two O-H bonds form an angle of 104.5 degrees, so the molecule is bent.',
      'Oxygen pulls shared electrons toward itself, leaving it slightly negative and the hydrogens slightly positive. The bent shape keeps these charges from cancelling, so water is polar.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Atom('O', 'O', at: P(0, 0), tone: charged ? 'accent' : 'main'),
          Atom('H1', 'H', at: P(-dx, dy), tone: 'other'),
          Atom('H2', 'H', at: P(dx, dy), tone: 'other'),
          if (charged)
            Node('dO', 'δ−', at: P(0, -0.9), shape: 'pill', tone: 'accent'),
          if (charged)
            Node('dH1', 'δ+', at: P(-dx * 1.7, dy * 1.5), shape: 'pill', tone: 'other'),
          if (charged)
            Node('dH2', 'δ+', at: P(dx * 1.7, dy * 1.5), shape: 'pill', tone: 'other'),
        ],
        links: [
          Link('O', 'H1', style: 'bond'),
          Link('O', 'H2', style: 'bond'),
        ],
      ),
    ],
    values: [
      Value('Bond angle', '104.5°'),
      Value('Shape', f.step == 0 ? 'two bonds' : 'bent'),
      Value('Polar', charged ? 'yes' : 'not yet'),
    ],
  );
}