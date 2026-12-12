import 'dart:math';
import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms', 'Bent shape', 'Partial charges', 'Polar molecule'],
  look: 'studio',
);

Scene frame(Frame f) {
  final angle = f.step == 0 ? 180.0 : 104.5;
  final half = angle / 2 * pi / 180;
  final sx = 1.4 * sin(half);
  final sy = 1.4 * cos(half);
  final charged = f.step >= 2;

  return Scene(
    caption: [
      'Oxygen bonds to two hydrogen atoms.',
      'The two bonds spread to 104.5°, so the molecule is bent.',
      'Oxygen pulls shared electrons harder, so O is slightly negative (δ−) and each H is slightly positive (δ+).',
      'The charges do not cancel, so the molecule has a net dipole and is polar.',
    ][f.step],
    parts: [
      Diagram(
        things: [
          Atom('o', 'O', at: P(0, 0), tone: charged ? 'bad' : 'main'),
          Atom('h1', 'H', at: P(-sx, sy), tone: charged ? 'accent' : 'main'),
          Atom('h2', 'H', at: P(sx, sy), tone: charged ? 'accent' : 'main'),
          if (charged) Node('dm', 'δ−', at: P(0, -0.9), shape: 'pill', tone: 'bad'),
          if (charged) Node('dh1', 'δ+', at: P(-sx - 0.7, sy), shape: 'pill', tone: 'accent'),
          if (charged) Node('dh2', 'δ+', at: P(sx + 0.7, sy), shape: 'pill', tone: 'accent'),
          if (f.step == 3) Node('net', 'Net dipole', at: P(0, 1.9), shape: 'pill', tone: 'accent'),
        ],
        links: [
          Link('o', 'h1', style: 'bond'),
          Link('o', 'h2', style: 'bond'),
          if (f.step == 3) Link('net', 'o', style: 'arrow', tone: 'accent'),
        ],
      ),
    ],
    values: [
      Value('Bond angle', angle, unit: '°'),
    ],
  );
}