import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms', 'Bent shape', 'Partial charges', 'Polar'],
  look: 'studio',
);

Scene frame(Frame f) {
  final half = 52.25 * pi / 180;
  final s = sin(half);
  final c = cos(half);
  final charged = f.step >= 2;
  final polar = f.step == 3;

  const captions = [
    'Water has two hydrogen atoms bonded to one oxygen atom.',
    'The H–O–H angle is 104.5°, so the molecule is bent, not linear.',
    'Oxygen pulls bonding electrons toward itself, leaving partial charges.',
    'The charges do not cancel, so water is a polar molecule.',
  ];

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(
        things: <Thing>[
          Atom('o', 'O', at: P(0, 0), tone: polar ? 'accent' : 'main'),
          Atom('h1', 'H', at: P(-s, -c), tone: charged ? 'accent' : 'main'),
          Atom('h2', 'H', at: P(s, -c), tone: charged ? 'accent' : 'main'),
          if (charged)
            Node('dp1', 'δ+', at: P(-1.5, -1.3), shape: 'pill', tone: 'accent'),
          if (charged)
            Node('dp2', 'δ+', at: P(1.5, -1.3), shape: 'pill', tone: 'accent'),
          if (charged)
            Node('dm', 'δ-', at: P(0, 0.9), shape: 'pill', tone: 'other'),
        ],
        links: <Link>[
          Link('o', 'h1', style: 'bond', tone: 'main'),
          Link('o', 'h2', style: 'bond', tone: 'main'),
        ],
      ),
    ],
    values: <Value>[
      if (f.step >= 1) Value('H–O–H angle', 104.5, unit: '°'),
      if (polar) Value('Molecule', 'Polar'),
    ],
  );
}