import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Two hydrogens', 'Bent shape', 'Partial charges'],
  look: 'lab',
);

Scene frame(Frame f) {
  final captions = [
    'One oxygen atom shares electrons with two hydrogen atoms, forming two O-H bonds.',
    'The two bonds spread apart to an angle of 104.5 degrees, so the molecule is bent, not straight.',
    'Oxygen pulls the shared electrons toward itself, leaving it slightly negative and the hydrogens slightly positive. The bent shape makes the molecule polar.',
  ];

  final spots = <Spot>[];
  if (f.step == 0) {
    spots.add(Spot('hydrogen1', label: 'Hydrogen', tone: 'accent'));
    spots.add(Spot('hydrogen2', label: 'Hydrogen', tone: 'accent'));
  } else if (f.step == 1) {
    spots.add(Spot('oxygen', label: 'Oxygen', tone: 'accent'));
  } else {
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
          spots: spots,
          params: [Param('vibrate', f.step == 1 ? 0.6 : 0.2)],
        ),
      ]),
    ],
    values: [
      Value('Bond angle', '104.5°'),
      Value('Shape', f.step == 0 ? 'forming' : 'bent'),
      Value('Polar', f.step == 2 ? 'yes' : 'not yet'),
    ],
  );
}