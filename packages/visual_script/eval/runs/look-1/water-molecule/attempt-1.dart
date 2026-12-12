import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms and bonds', 'Bent shape', 'Partial charges'],
  look: 'lab',
);

Scene frame(Frame f) {
  final half = 52.25 * pi / 180;
  final hx = 2 * sin(half);
  final hy = 2 * cos(half);
  final bent = f.step >= 1;
  final charged = f.step == 2;

  final caption = [
    'Oxygen bonds to two hydrogen atoms, sharing electrons in each bond.',
    'The two bonds meet at 104.5 degrees, so the molecule is bent, not straight.',
    'Oxygen pulls the shared electrons toward itself. Oxygen becomes slightly negative and each hydrogen slightly positive.',
  ][f.step];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Atom('o', 'O', at: P(0, 0), tone: 'main'),
        Atom('h1', 'H', at: P(-hx, hy), tone: 'other'),
        Atom('h2', 'H', at: P(hx, hy), tone: 'other'),
        if (charged)
          Node('dneg', 'δ−', at: P(0, -1.4), shape: 'pill', tone: 'accent'),
        if (charged)
          Node('dpos1', 'δ+', at: P(-hx - 1.2, hy + 0.3), shape: 'pill', tone: 'accent'),
        if (charged)
          Node('dpos2', 'δ+', at: P(hx + 1.2, hy + 0.3), shape: 'pill', tone: 'accent'),
      ], links: [
        Link('o', 'h1', style: 'bond', tone: bent ? 'accent' : 'main'),
        Link('o', 'h2', style: 'bond', tone: bent ? 'accent' : 'main'),
      ]),
    ],
    values: [
      Value('Bond angle', bent ? '104.5°' : '—'),
      Value('Polarity', charged ? 'Polar' : '—'),
    ],
  );
}