import 'package:visual/visual.dart';

Visual visual() => Visual(
  title: 'Parts of an animal cell',
  steps: ['Cell membrane', 'Nucleus', 'Mitochondria', 'Endoplasmic reticulum', 'Golgi apparatus'],
  look: 'body',
);

Scene frame(Frame f) {
  String hi(int i) => f.step == i ? 'accent' : 'main';
  return Scene(
    caption: [
      'The cell membrane encloses the cell and controls what passes in and out.',
      'The nucleus holds the DNA and directs the cell\'s activities.',
      'Mitochondria release energy from food to power the cell.',
      'The endoplasmic reticulum is a network of membranes that makes and transports proteins and lipids.',
      'The Golgi apparatus sorts, packages and ships proteins out of the cell.',
    ][f.step],
    parts: [
      Diagram(things: [
        Blob('cell', label: 'Cell membrane', at: P(3, 2), w: 7, h: 4.4, tone: f.step == 0 ? 'accent' : 'other'),
        Prop('nuc', 'nucleus', label: 'Nucleus', at: P(2, 1.8), size: 1.6, tone: hi(1)),
        Prop('mito', 'mitochondrion', label: 'Mitochondria', at: P(4.6, 1.2), tone: hi(2)),
        Blob('er', label: 'Endoplasmic reticulum', at: P(4.6, 2.9), w: 2.6, h: 1.3, tone: hi(3)),
        Prop('golgi', 'golgi', label: 'Golgi apparatus', at: P(5.6, 3.5), tone: hi(4)),
      ]),
    ],
    values: [
      Value('Part', ['Membrane', 'Nucleus', 'Mitochondria', 'ER', 'Golgi'][f.step]),
    ],
  );
}