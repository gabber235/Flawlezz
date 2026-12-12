import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms', 'Bonds', 'Bent shape', 'Partial charges'],
  inputs: [],
);

Scene frame(Frame f) {
  final step = f.step;

  // Atoms start apart in step 0 and move into the bent geometry from step 1.
  final o = P(80, 25);
  final h1 = step == 0 ? P(40, 72) : P(48, 50);
  final h2 = step == 0 ? P(120, 72) : P(112, 50);

  final bonds = <Shape>[
    Seg('b1', o, h1, tone: 'main'),
    Seg('b2', o, h2, tone: 'main'),
  ];

  final atoms = <Shape>[
    Circle('O', o, 9, tone: 'other'),
    Circle('H1', h1, 6, tone: 'main'),
    Circle('H2', h2, 6, tone: 'main'),
    Label('lO', o, 'O', tone: 'main'),
    Label('lH1', h1, 'H', tone: 'main'),
    Label('lH2', h2, 'H', tone: 'main'),
  ];

  // Arc marking the 104.5 degree angle at the oxygen atom.
  final arc = <Shape>[
    Poly('arc', [
      P(70.5, 32.3),
      P(74.7, 35.8),
      P(80, 37),
      P(85.3, 35.8),
      P(89.5, 32.3),
    ], tone: 'accent'),
    Label('ang', P(80, 46), '104.5°', tone: 'accent'),
  ];

  // Partial charges and the net dipole arrow.
  final charges = <Shape>[
    Label('dO', P(80, 8), 'δ−', tone: 'accent', big: true),
    Label('dH1', P(30, 50), 'δ+', tone: 'other', big: true),
    Label('dH2', P(130, 50), 'δ+', tone: 'other', big: true),
    Seg('dip', P(80, 72), P(80, 58), tone: 'accent', arrow: true),
    Label('dipL', P(80, 82), 'net dipole'),
  ];

  final parts = <Shape>[
    if (step >= 1) ...bonds,
    ...atoms,
    if (step >= 2) ...arc,
    if (step >= 3) ...charges,
  ];

  final captions = [
    'Oxygen and two hydrogen atoms, not yet bonded.',
    'Each hydrogen shares electrons with oxygen, forming two O–H bonds.',
    'The two bonds form a bent shape with an angle of 104.5°.',
    'Oxygen pulls shared electrons toward itself, so it is partly negative (δ−) and the hydrogens are partly positive (δ+). The bent shape keeps these charges from cancelling, so water is polar.',
  ];

  return Scene(
    caption: captions[step],
    parts: [Sketch(parts)],
    values: [
      if (step >= 2) Value('Angle', 104.5, unit: '°'),
      if (step >= 3) Value('Polar', 'yes'),
    ],
  );
}