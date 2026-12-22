import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Water: bent and polar',
  steps: ['Two hydrogens, one oxygen', 'The bent shape', 'Partial charges'],
  inputs: [Input('heat', 'Temperature', 0.2, min: 0, max: 1)],
  look: 'lab',
);

Scene frame(Frame f) {
  final s = f.step;
  final heat = f.number('heat');
  return Scene(
    caption: [
      'A water molecule is one oxygen atom bonded to two hydrogen atoms.',
      'Two lone pairs on the oxygen push the hydrogens together, bending the molecule to 104.5 degrees.',
      'Oxygen pulls the shared electrons closer, so it is slightly negative and the hydrogens slightly positive. The bent shape keeps these charges apart, so water is polar.',
    ][s],
    parts: [
      Diagram(
        things: <Thing>[
          Subject('w', 'water-molecule', at: P(0, 0), size: 3.2, tone: 'main',
              spots: [
                if (s == 0) Spot('oxygen', label: 'Oxygen'),
                if (s == 0) Spot('hydrogen1', label: 'Hydrogen'),
                if (s == 1) Spot('lonePairs', label: 'Lone pairs', tone: 'accent'),
                if (s == 1) Spot('bond', label: 'Covalent bond'),
                if (s == 2) Spot('charges', label: 'Partial charges', tone: 'accent'),
              ],
              params: [Param('vibrate', heat)]),
        ],
      ),
    ],
    values: [
      Value('Bond angle', s == 0 ? 'not yet' : 104.5, unit: s == 0 ? '' : '°'),
      Value('Oxygen', s >= 2 ? 'slightly negative' : 'neutral atom'),
      Value('Polar', s >= 2 ? 'yes' : 'not yet'),
      Value('Vibration', (heat * 100).round(), unit: '%'),
    ],
  );
}