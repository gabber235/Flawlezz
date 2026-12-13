import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Two hydrogens, one oxygen', 'A bent shape', 'Partial charges'],
  look: 'lab',
);

Scene frame(Frame f) {
  final captions = [
    'Each hydrogen shares an electron pair with the oxygen, forming two O–H bonds.',
    'The two bonds meet at 104.5 degrees, so the molecule is bent, not straight.',
    'Oxygen pulls the shared electrons toward itself, so it is slightly negative and the hydrogens are slightly positive.',
  ];

  final spots = <Spot>[];
  if (f.step == 0) {
    spots.add(Spot('hydrogen1', label: 'Hydrogen', tone: 'accent'));
    spots.add(Spot('hydrogen2', label: 'Hydrogen', tone: 'accent'));
  } else if (f.step == 1) {
    spots.add(Spot('lonePairs', label: 'Lone pairs', tone: 'accent'));
  } else {
    spots.add(Spot('oxygen', label: 'Oxygen δ−', tone: 'accent'));
    spots.add(Spot('charges', label: 'Partial charges', tone: 'accent'));
  }

  return Scene(
    caption: captions[f.step],
    parts: [
      Diagram(things: [
        Subject(
          'w',
          'water-molecule',
          at: P(0, 0),
          size: 3,
          tone: 'main',
          spots: spots,
          params: [Param('vibrate', f.step == 1 ? 0.6 : 0.2)],
        ),
      ]),
    ],
    values: [
      Value('Bond angle', '104.5°'),
      Value('Dipole', f.step >= 2 ? 'Yes' : 'Not yet'),
    ],
  );
}