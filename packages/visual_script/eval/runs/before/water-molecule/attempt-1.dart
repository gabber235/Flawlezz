import 'dart:math';

import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms', 'Bent shape', 'Partial charges', 'Polarity'],
  inputs: [],
);

final double _half = 52.25 * pi / 180;
final double _s = sin(_half);
final double _c = cos(_half);
final double _bl = 28.0;

Scene frame(Frame f) {
  final step = f.step;
  final bent = step >= 1;

  const oX = 80.0;
  const oY = 48.0;

  final h1 = bent
      ? P(oX - _bl * _s, oY + _bl * _c)
      : P(25.0, 70.0);
  final h2 = bent
      ? P(oX + _bl * _s, oY + _bl * _c)
      : P(135.0, 70.0);

  // Bond segment from edge of O to edge of H, along unit vector (ux, uy).
  Seg bond(String id, double ux, double uy) => Seg(
        id,
        P(oX + 9 * ux, oY + 9 * uy),
        P(oX + (_bl - 6) * ux, oY + (_bl - 6) * uy),
        tone: 'main',
      );

  // Arc across the H-O-H angle, drawn at radius 16 from O.
  final arcPts = <P>[];
  for (var i = 0; i <= 8; i++) {
    final t = -_half + 2 * _half * i / 8;
    arcPts.add(P(oX + 16 * sin(t), oY + 16 * cos(t)));
  }

  final captions = [
    'Oxygen and two hydrogen atoms, before they bond.',
    'Two O–H bonds meet at oxygen with an angle of 104.5°, so the molecule is bent.',
    'Oxygen pulls shared electrons toward itself, so it is partly negative (δ−) and each hydrogen is partly positive (δ+).',
    'The charges do not cancel because of the bent shape. The net dipole (μ) points from the hydrogens toward oxygen, so water is polar.',
  ];

  final shapes = <Shape>[
    if (bent) bond('b1', -_s, _c),
    if (bent) bond('b2', _s, _c),

    Circle('O', P(oX, oY), 9, tone: 'main', fill: false),
    Label('Olabel', P(oX, oY), 'O', tone: 'main'),

    Circle('H1', h1, 6, tone: 'main', fill: false),
    Label('H1label', h1, 'H', tone: 'main'),

    Circle('H2', h2, 6, tone: 'main', fill: false),
    Label('H2label', h2, 'H', tone: 'main'),

    if (step == 1)
      Poly('arc', arcPts, tone: 'accent'),
    if (step == 1)
      Label('angle', P(oX, 80.0), '104.5°', tone: 'accent'),

    if (step >= 2)
      Label('dO', P(63.0, 40.0), 'δ−', tone: 'accent'),
    if (step >= 2)
      Label('dH1', P(50.0, 78.0), 'δ+', tone: 'other'),
    if (step >= 2)
      Label('dH2', P(110.0, 78.0), 'δ+', tone: 'other'),

    if (step == 3)
      Seg('mu', P(oX, 82.0), P(oX, 30.0), tone: 'accent', arrow: true, dashed: true),
    if (step == 3)
      Label('muLabel', P(94.0, 28.0), 'μ', tone: 'accent'),
  ];

  return Scene(
    caption: captions[step],
    parts: [Sketch(shapes)],
    values: [
      if (bent) Value('Bond angle', 104.5, unit: '°'),
      if (bent) Value('Shape', 'bent'),
      if (step == 3) Value('Polar', 'yes'),
    ],
  );
}