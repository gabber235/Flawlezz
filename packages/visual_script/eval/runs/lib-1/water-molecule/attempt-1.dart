import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Two hydrogens, one oxygen', 'Bent shape', 'Partial charges', 'Polar molecule'],
  look: 'lab',
);

Scene frame(Frame f) {
  final spots = <Spot>[
    if (f.step == 1) Spot('lonePairs', label: 'Lone pairs', tone: 'accent'),
    if (f.step >= 2) Spot('charges', label: 'Partial charges', tone: 'accent'),
  ];
  return Scene(
    caption: [
      'A water molecule has one oxygen atom bonded to two hydrogen atoms.',
      'The bonds form a bent shape with an angle of 104.5 degrees, not a straight line.',
      'Oxygen pulls shared electrons toward itself, so it carries a partial negative charge and the hydrogens carry partial positive charges.',
      'The bent shape keeps the charges unbalanced, so water is a polar molecule.',
    ][f.step],
    parts: [
      Diagram(things: [
        Subject(
          'w',
          'water-molecule',
          at: P(0, 0),
          size: 3,
          tone: f.step == 3 ? 'accent' : 'main',
          spots: spots,
          params: [Param('vibrate', f.step == 1 ? 0.3 : 0)],
        ),
      ]),
    ],
    values: [
      Value('Bond angle', '104.5°'),
      Value('Polar', f.step >= 3 ? 'yes' : 'not yet'),
    ],
  );
}