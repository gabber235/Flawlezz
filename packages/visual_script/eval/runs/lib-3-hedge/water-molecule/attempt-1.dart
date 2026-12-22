import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Two hydrogens', 'Bent shape', 'Polar'],
  look: 'lab',
);

Scene frame(Frame f) {
  final caption = [
    'One oxygen atom bonds to two hydrogen atoms.',
    'The two bonds meet at 104.5 degrees, so the molecule is bent, not straight.',
    'Oxygen pulls shared electrons toward itself. The hydrogens become slightly positive and the oxygen slightly negative, so the molecule is polar.',
  ][f.step];

  final spots = <Spot>[
    if (f.step == 0) Spot('oxygen', label: 'Oxygen'),
    if (f.step == 0) Spot('bond', label: 'Covalent bond'),
    if (f.step == 1) Spot('lonePairs', label: 'Lone pairs'),
    if (f.step == 2) Spot('charges', label: 'Partial charges', tone: 'accent'),
  ];

  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject(
          'w',
          'water-molecule',
          at: P(0, 0),
          size: 3,
          spots: spots,
          params: [Param('vibrate', f.step == 1 ? 0.4 : 0.1)],
        ),
      ]),
    ],
    values: [
      Value('Bond angle', '104.5°'),
      Value('Polar', f.step == 2 ? 'yes' : 'not yet'),
    ],
  );
}