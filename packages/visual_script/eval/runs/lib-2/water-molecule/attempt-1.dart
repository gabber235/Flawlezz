import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'The water molecule',
  steps: ['Atoms', 'Bent shape', 'Partial charges', 'Polar'],
  look: 'lab',
);

Scene frame(Frame f) {
  final marks = [
    [Spot('oxygen', label: 'Oxygen', tone: 'accent'), Spot('hydrogen1', label: 'Hydrogen')],
    [Spot('bond', label: '104.5° angle', tone: 'accent')],
    [Spot('charges', label: 'δ− on O, δ+ on H', tone: 'accent')],
    [Spot('charges', label: 'Uneven charge', tone: 'accent'), Spot('lonePairs', label: 'Lone pairs', tone: 'muted')],
  ][f.step];
  final caption = [
    'Water has one oxygen atom bonded to two hydrogen atoms.',
    'The two bonds form a bent shape, with an angle of 104.5 degrees.',
    'Oxygen pulls shared electrons toward itself, so it is slightly negative and the hydrogens are slightly positive.',
    'The bent shape and uneven charge make water a polar molecule.',
  ][f.step];
  return Scene(
    caption: caption,
    parts: [
      Diagram(things: [
        Subject('w', 'water-molecule', at: P(0, 0), size: 3.5, spots: marks, params: [Param('vibrate', 0.2)]),
      ]),
    ],
    values: [
      Value('Angle', '104.5°'),
      Value('Polar', f.step == 3 ? 'yes' : 'not yet'),
    ],
  );
}