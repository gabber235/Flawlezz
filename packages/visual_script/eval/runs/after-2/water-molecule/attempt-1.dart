import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms and bonds', 'Bent shape', 'Partial charges'],
);

Scene frame(Frame f) {
  final half = 104.5 * pi / 180 / 2;
  final dx = sin(half);
  final dy = cos(half);
  final charged = f.step == 2;
  final o = P(0, 0.5);
  final h1 = P(-dx, 0.5 - dy);
  final h2 = P(dx, 0.5 - dy);

  return Scene(
    caption: [
      'Two hydrogen atoms are each bonded to one oxygen atom.',
      'The two bonds form a bent shape with an angle of 104.5 degrees.',
      'Oxygen pulls shared electrons toward itself, so it carries a partial negative charge. Each hydrogen carries a partial positive charge.',
    ][f.step],
    parts: [
      Diagram(
        things: <Thing>[
          Atom('o', 'O', at: o, tone: charged ? 'bad' : 'main'),
          Atom('h1', 'H', at: h1, tone: charged ? 'good' : 'main'),
          Atom('h2', 'H', at: h2, tone: charged ? 'good' : 'main'),
          if (charged) Node('dO', 'δ−', at: P(0, 1.4), shape: 'pill', tone: 'bad'),
          if (charged) Node('dH1', 'δ+', at: P(-1.6, -0.4), shape: 'pill', tone: 'good'),
          if (charged) Node('dH2', 'δ+', at: P(1.6, -0.4), shape: 'pill', tone: 'good'),
        ],
        links: [
          Link('o', 'h1', style: 'bond', tone: f.step == 1 ? 'accent' : 'muted'),
          Link('o', 'h2', style: 'bond', tone: f.step == 1 ? 'accent' : 'muted'),
        ],
      ),
    ],
    values: [Value('Bond angle', 104.5, unit: '°')],
  );
}